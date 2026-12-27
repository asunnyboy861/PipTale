import Foundation

struct ScriptContext {
    var appName: String
    var category: String = "iOS app"
    var oneLine: String
    var facts: [String]
    var duration: Double
    var tone: String
    var tapCount: Int
    var locale: String = "en-US"

    var displayAppName: String {
        let trimmed = appName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "this app" : trimmed
    }
}

protocol DirectorProvider {
    var name: String { get }
    func generateScripts(_ ctx: ScriptContext, count: Int) async throws -> [ReelScript]
}

enum DirectorError: LocalizedError, Equatable {
    case unavailable
    case notEntitled
    case receiptRejected
    case rateLimited
    case network
    case server(Int)
    case invalidOutput

    var errorDescription: String? {
        switch self {
        case .unavailable: return String(localized: "This AI provider is not available right now.")
        case .notEntitled: return String(localized: "Cloud Director is a Pro feature.")
        case .receiptRejected: return String(localized: "We couldn't confirm your purchase with the cloud. Restore purchases or contact support.")
        case .rateLimited: return String(localized: "Cloud Director is busy right now — we used smart templates instead.")
        case .network: return String(localized: "Cloud Director is unreachable — we used a fallback instead.")
        case .server(let code): return String(localized: "Cloud Director returned an error (\(code)).")
        case .invalidOutput: return String(localized: "The AI returned an unusable script — we used smart templates instead.")
        }
    }
}

enum DirectorPrompt {
    static let system = """
    You write short-form video scripts for US app promo videos.
    Rules: spoken American English, short sentences, concrete, no buzzwords, no emojis.
    Never use the words revolutionary, game-changing, ultimate, amazing, unlock the power.
    Only mention features that appear in the Facts. Never invent numbers or features.
    Return only JSON that matches the requested schema.
    """

    static func user(_ ctx: ScriptContext, count: Int) -> String {
        let facts = ctx.facts.isEmpty ? "none provided" : ctx.facts.joined(separator: "; ")
        let pitch = ctx.oneLine.isEmpty ? "none provided" : ctx.oneLine
        return """
        Write \(count) distinct scripts for a \(Int(ctx.duration)) second vertical promo video.
        App: \(ctx.displayAppName) — \(ctx.category)
        One-liner: \(pitch)
        Facts: \(facts)
        Visuals: a real screen recording with \(ctx.tapCount) on-screen taps, plus a small presenter picture-in-picture.
        Tone: \(ctx.tone).
        Return JSON: {"scripts":[{"hook":"...","lines":["...","..."],"cta":"...","caption":"...","hashtags":["..."],"emphasis":["..."]}]}
        Each hook must be 9 words or fewer. Each script needs 3 or 4 lines, each under 12 words.
        """
    }
}

enum ScriptSanitizer {
    private static let banned: [String] = ["revolutionary", "game-changing", "game changing", "ultimate", "unlock the power"]

    static func sanitize(_ raw: [ReelScript], ctx: ScriptContext, provider: String, count: Int) -> [ReelScript] {
        var out: [ReelScript] = []
        for item in raw {
            var hook = clean(item.hook)
            for word in banned {
                hook = hook.replacingOccurrences(of: word, with: "", options: .caseInsensitive)
            }
            hook = hook.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !hook.isEmpty else { continue }
            if hook.split(separator: " ").count > 14 {
                hook = hook.split(separator: " ").prefix(14).joined(separator: " ")
            }

            var lines = item.lines.map { clean($0) }.filter { !$0.isEmpty }
            if lines.count > 4 { lines = Array(lines.prefix(4)) }

            var cta = clean(item.cta)
            if cta.isEmpty { cta = "Free on the App Store. Link in bio." }
            if cta.split(separator: " ").count > 10 {
                cta = cta.split(separator: " ").prefix(10).joined(separator: " ")
            }

            var caption = clean(item.captionText)
            if caption.count > 140 { caption = String(caption.prefix(140)) }
            if caption.isEmpty { caption = hook }

            var tags = item.hashtags
                .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "# ")).lowercased() }
                .filter { !$0.isEmpty }
            tags = Array(Array(Set(tags)).prefix(5))
            if tags.count < 3 {
                for fallback in ["indiedev", "iosdev", "appstore"] where tags.count < 3 && !tags.contains(fallback) {
                    tags.append(fallback)
                }
            }

            var script = ReelScript(
                hook: hook,
                lines: lines,
                cta: cta,
                captionText: caption,
                hashtags: tags,
                locale: ctx.locale,
                provider: provider,
                emphasis: item.emphasis
            )
            if script.lines.isEmpty {
                script.lines = ["Watch this."]
            }
            out.append(script)
        }
        // Dedupe hooks
        var seen = Set<String>()
        out = out.filter { seen.insert($0.hook.lowercased()).inserted }
        return Array(out.prefix(count))
    }

    private static func clean(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\"", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
