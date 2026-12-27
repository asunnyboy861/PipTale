import Foundation
import StoreKit

struct GLMDirector: DirectorProvider {
    let name = "glm"

    static let appId = "piptale"
    static let proxyURL = URL(string: "https://cramjam-api.calcs.top")!
    static let fallbackURL = URL(string: "https://cramjam-proxy.iocompile67692.workers.dev")!
    static let model = "glm-5.3-flash"

    private var devKey: String? {
        guard let url = Bundle.main.url(forResource: "GLMProxySecret", withExtension: "txt"),
              let raw = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let key = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return key.isEmpty ? nil : key
    }

    private var userId: String {
        if let id = KeychainHelper.read("glm_user_id") { return id }
        let id = UUID().uuidString
        KeychainHelper.save(id, account: "glm_user_id")
        return id
    }

    private func currentEntitlementJWS() async -> String? {
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            guard transaction.revocationDate == nil else { continue }
            guard transaction.productType == .autoRenewable || transaction.productType == .nonConsumable else { continue }
            if let expiry = transaction.expirationDate, expiry < Date() { continue }
            let jws = result.jwsRepresentation
            if !jws.isEmpty { return jws }
        }
        return nil
    }

    func generateScripts(_ ctx: ScriptContext, count: Int) async throws -> [ReelScript] {
        let payload: [String: Any] = [
            "model": Self.model,
            "messages": [
                ["role": "system", "content": DirectorPrompt.system],
                ["role": "user", "content": DirectorPrompt.user(ctx, count: count)]
            ],
            "thinking": ["level": "low"],
            "max_tokens": 8192,
            "response_format": ["type": "json_object"]
        ]
        var body: [String: Any] = [
            "appId": Self.appId,
            "userId": userId,
            "payload": payload
        ]
        if let jws = await currentEntitlementJWS() {
            body["appTransaction"] = jws
        } else if let devKey {
            body["devKey"] = devKey
        } else {
            throw DirectorError.notEntitled
        }
        let text = try await sendWithFallback(body: body)
        guard let jsonData = extractJSON(text),
              let envelope = try? JSONDecoder().decode(ScriptEnvelope.self, from: jsonData) else {
            throw DirectorError.invalidOutput
        }
        let raw = envelope.scripts.map { payload in
            ReelScript(
                hook: payload.hook,
                lines: payload.lines,
                cta: payload.cta,
                captionText: payload.caption ?? "",
                hashtags: payload.hashtags ?? [],
                locale: ctx.locale,
                provider: "glm",
                emphasis: payload.emphasis ?? []
            )
        }
        let clean = ScriptSanitizer.sanitize(raw, ctx: ctx, provider: "glm", count: count)
        guard !clean.isEmpty else { throw DirectorError.invalidOutput }
        return clean
    }

    private func extractJSON(_ text: String) -> Data? {
        var cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```") {
            if let firstNewline = cleaned.firstIndex(of: "\n") {
                cleaned = String(cleaned[cleaned.index(after: firstNewline)...])
            }
            if cleaned.hasSuffix("```") { cleaned = String(cleaned.dropLast(3)) }
        }
        guard let start = cleaned.firstIndex(of: "{"), let end = cleaned.lastIndex(of: "}"), start < end else {
            return nil
        }
        return String(cleaned[start...end]).data(using: .utf8)
    }

    private func sendWithFallback(body: [String: Any]) async throws -> String {
        do {
            return try await send(url: Self.proxyURL, body: body)
        } catch let error as DirectorError {
            if case .server = error {
                return try await send(url: Self.fallbackURL, body: body)
            }
            throw error
        } catch {
            do {
                return try await send(url: Self.fallbackURL, body: body)
            } catch {
                throw DirectorError.network
            }
        }
    }

    private func send(url: URL, body: [String: Any]) async throws -> String {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            throw DirectorError.network
        }
        guard let http = response as? HTTPURLResponse else { throw DirectorError.network }
        switch http.statusCode {
        case 200:
            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let choices = json["choices"] as? [[String: Any]],
                  let message = choices.first?["message"] as? [String: Any],
                  let content = message["content"] as? String, !content.isEmpty else {
                throw DirectorError.invalidOutput
            }
            return content
        case 401:
            throw DirectorError.receiptRejected
        case 429:
            throw DirectorError.rateLimited
        default:
            throw DirectorError.server(http.statusCode)
        }
    }
}
