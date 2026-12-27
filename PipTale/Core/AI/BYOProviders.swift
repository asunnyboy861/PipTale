import Foundation

enum BYOProviderKind: String, Codable, CaseIterable, Identifiable {
    case openAI, anthropic, gemini, deepSeek, glm, custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openAI: return "GPT"
        case .anthropic: return "Claude"
        case .gemini: return "Gemini"
        case .deepSeek: return "DeepSeek"
        case .glm: return String(localized: "GLM (Z.ai / BigModel)")
        case .custom: return String(localized: "Custom")
        }
    }

    var defaultBaseURL: String {
        switch self {
        case .openAI: return "https://api.openai.com/v1"
        case .anthropic: return "https://api.anthropic.com/v1"
        case .gemini: return "https://generativelanguage.googleapis.com/v1beta"
        case .deepSeek: return "https://api.deepseek.com/v1"
        case .glm: return "https://api.z.ai/api/paas/v4"
        case .custom: return ""
        }
    }

    var modelPlaceholder: String {
        switch self {
        case .openAI: return "e.g. gpt-4o-mini"
        case .anthropic: return "e.g. claude-3-5-haiku"
        case .gemini: return "e.g. gemini-2.5-flash"
        case .deepSeek: return "e.g. deepseek-chat"
        case .glm: return "e.g. glm-5.3-flash"
        case .custom: return String(localized: "Your model name")
        }
    }
}

struct BYOProviderConfig: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var kind: BYOProviderKind = .openAI
    var displayName: String = ""
    var baseURL: String = BYOProviderKind.openAI.defaultBaseURL
    var model: String = ""
    var supportsVision: Bool = false
    var enabled: Bool = true

    var trimmedBaseURL: String {
        var url = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while url.hasSuffix("/") { url.removeLast() }
        return url
    }

    var trimmedModel: String {
        model.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isConfigured: Bool {
        enabled && !trimmedModel.isEmpty && !trimmedBaseURL.isEmpty
    }

    var displayTitle: String {
        let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? kind.displayName : name
    }
}

@MainActor
final class AIProviderStore: ObservableObject {
    static let shared = AIProviderStore()

    @Published var configs: [BYOProviderConfig] = []

    private let defaultsKey = "byo_providers_v1"

    init() {
        load()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey) else {
            configs = []
            return
        }
        configs = (try? JSONDecoder().decode([BYOProviderConfig].self, from: data)) ?? []
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(configs) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }

    func key(for id: UUID) -> String? {
        let value = KeychainHelper.read("byo_\(id.uuidString)")
        guard let value, !value.isEmpty else { return nil }
        return value
    }

    func setKey(_ key: String, for id: UUID) {
        if key.isEmpty {
            KeychainHelper.delete("byo_\(id.uuidString)")
        } else {
            KeychainHelper.save(key, account: "byo_\(id.uuidString)")
        }
    }

    func upsert(_ config: BYOProviderConfig, key: String?) {
        if let index = configs.firstIndex(where: { $0.id == config.id }) {
            configs[index] = config
        } else {
            configs.append(config)
        }
        if let key {
            setKey(key, for: config.id)
        }
        persist()
    }

    func remove(_ config: BYOProviderConfig) {
        configs.removeAll { $0.id == config.id }
        KeychainHelper.delete("byo_\(config.id.uuidString)")
        persist()
    }

    func activeConfig() -> (config: BYOProviderConfig, key: String)? {
        for config in configs where config.isConfigured {
            if let key = key(for: config.id) {
                return (config, key)
            }
        }
        return nil
    }
}

struct ScriptEnvelope: Codable {
    var scripts: [ScriptPayload]
}

struct ScriptPayload: Codable {
    var hook: String
    var lines: [String]
    var cta: String
    var caption: String?
    var hashtags: [String]?
    var emphasis: [String]?
}

enum BYOClient {
    private static func extractJSON(_ text: String) -> Data? {
        var cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```") {
            if let firstNewline = cleaned.firstIndex(of: "\n") {
                cleaned = String(cleaned[cleaned.index(after: firstNewline)...])
            }
            if cleaned.hasSuffix("```") {
                cleaned = String(cleaned.dropLast(3))
            }
        }
        guard let start = cleaned.firstIndex(of: "{"), let end = cleaned.lastIndex(of: "}"), start < end else {
            return nil
        }
        return String(cleaned[start...end]).data(using: .utf8)
    }

    static func requestBodies(kind: BYOProviderKind, baseURL: String, model: String, apiKey: String, system: String, user: String, maxTokens: Int) -> URLRequest? {
        guard let url = requestURL(kind: kind, baseURL: baseURL, model: model, apiKey: apiKey) else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 45
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        switch kind {
        case .openAI, .deepSeek, .glm, .custom:
            req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            let body: [String: Any] = [
                "model": model,
                "messages": [
                    ["role": "system", "content": system],
                    ["role": "user", "content": user]
                ],
                "temperature": 0.9,
                "response_format": ["type": "json_object"]
            ]
            req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        case .anthropic:
            req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            let body: [String: Any] = [
                "model": model,
                "max_tokens": maxTokens,
                "system": system,
                "messages": [
                    ["role": "user", "content": user]
                ]
            ]
            req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        case .gemini:
            let body: [String: Any] = [
                "systemInstruction": ["parts": [["text": system]]],
                "contents": [["role": "user", "parts": [["text": user]]]],
                "generationConfig": [
                    "temperature": 0.9,
                    "responseMimeType": "application/json",
                    "maxOutputTokens": maxTokens
                ]
            ]
            req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        return req
    }

    private static func requestURL(kind: BYOProviderKind, baseURL: String, model: String, apiKey: String) -> URL? {
        var base = baseURL
        while base.hasSuffix("/") { base.removeLast() }
        switch kind {
        case .openAI, .deepSeek, .glm, .custom:
            return URL(string: base + "/chat/completions")
        case .anthropic:
            return URL(string: base + "/messages")
        case .gemini:
            let encoded = model.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? model
            let key = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? apiKey
            return URL(string: "\(base)/models/\(encoded):generateContent?key=\(key)")
        }
    }

    private static func extractText(kind: BYOProviderKind, data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        switch kind {
        case .openAI, .deepSeek, .glm, .custom:
            guard let choices = json["choices"] as? [[String: Any]], let first = choices.first,
                  let message = first["message"] as? [String: Any] else { return nil }
            return message["content"] as? String
        case .anthropic:
            guard let content = json["content"] as? [[String: Any]] else { return nil }
            return content.compactMap { $0["text"] as? String }.joined()
        case .gemini:
            guard let candidates = json["candidates"] as? [[String: Any]], let first = candidates.first,
                  let content = first["content"] as? [String: Any],
                  let parts = content["parts"] as? [[String: Any]] else { return nil }
            return parts.compactMap { $0["text"] as? String }.joined()
        }
    }

    static func fetchScripts(config: BYOProviderConfig, apiKey: String, ctx: ScriptContext, count: Int) async throws -> [ReelScript] {
        guard let req = requestBodies(
            kind: config.kind,
            baseURL: config.trimmedBaseURL,
            model: config.trimmedModel,
            apiKey: apiKey,
            system: DirectorPrompt.system,
            user: DirectorPrompt.user(ctx, count: count),
            maxTokens: 2048
        ) else {
            throw DirectorError.unavailable
        }
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw DirectorError.network }
        switch http.statusCode {
        case 200: break
        case 401, 403: throw DirectorError.notEntitled
        case 429: throw DirectorError.rateLimited
        default: throw DirectorError.server(http.statusCode)
        }
        guard let text = extractText(kind: config.kind, data: data), !text.isEmpty,
              let jsonData = extractJSON(text),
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
                provider: "byo:\(config.kind.rawValue)",
                emphasis: payload.emphasis ?? []
            )
        }
        let clean = ScriptSanitizer.sanitize(raw, ctx: ctx, provider: "byo:\(config.kind.rawValue)", count: count)
        guard !clean.isEmpty else { throw DirectorError.invalidOutput }
        return clean
    }

    static func testConnection(config: BYOProviderConfig, apiKey: String) async -> Result<String, Error> {
        guard let req = requestBodies(
            kind: config.kind,
            baseURL: config.trimmedBaseURL,
            model: config.trimmedModel,
            apiKey: apiKey,
            system: "You are a connectivity check. Reply with OK.",
            user: "Reply with OK",
            maxTokens: 512
        ) else {
            return .failure(DirectorError.unavailable)
        }
        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse else { return .failure(DirectorError.network) }
            guard http.statusCode == 200 else { return .failure(DirectorError.server(http.statusCode)) }
            guard let text = extractText(kind: config.kind, data: data), !text.isEmpty else {
                return .failure(DirectorError.invalidOutput)
            }
            return .success(text)
        } catch {
            return .failure(DirectorError.network)
        }
    }
}

struct BYODirector: DirectorProvider {
    let config: BYOProviderConfig
    let apiKey: String

    var name: String { "byo:\(config.kind.rawValue)" }

    func generateScripts(_ ctx: ScriptContext, count: Int) async throws -> [ReelScript] {
        try await BYOClient.fetchScripts(config: config, apiKey: apiKey, ctx: ctx, count: count)
    }
}
