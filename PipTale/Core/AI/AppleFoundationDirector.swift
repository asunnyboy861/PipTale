import Foundation

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
@Generable
struct GeneratedScriptItem {
    @Guide(description: "A 3-second spoken hook in casual US English, at most 9 words, no emojis, no hype words")
    var hook: String
    @Guide(description: "3 to 4 spoken lines that explain what the viewer sees, each under 12 words")
    var lines: [String]
    @Guide(description: "One call to action, at most 8 words")
    var cta: String
    @Guide(description: "A posting caption, at most 100 characters")
    var caption: String
    @Guide(description: "3 to 5 lowercase hashtags without the # symbol")
    var hashtags: [String]
    @Guide(description: "Words that should be stressed when spoken")
    var emphasis: [String]
}

@available(iOS 26.0, *)
@Generable
struct GeneratedScriptPack {
    @Guide(description: "Three distinct short-form video scripts")
    var scripts: [GeneratedScriptItem]
}

@available(iOS 26.0, *)
struct AppleFoundationDirector: DirectorProvider {
    let name = "appleFM"

    static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability {
            return true
        }
        return false
    }

    func generateScripts(_ ctx: ScriptContext, count: Int) async throws -> [ReelScript] {
        guard case .available = SystemLanguageModel.default.availability else {
            throw DirectorError.unavailable
        }
        let session = LanguageModelSession(instructions: DirectorPrompt.system)
        do {
            let response = try await session.respond(
                to: DirectorPrompt.user(ctx, count: count),
                generating: GeneratedScriptPack.self
            )
            let raw = response.content.scripts.map { item in
                ReelScript(
                    hook: item.hook,
                    lines: item.lines,
                    cta: item.cta,
                    captionText: item.caption,
                    hashtags: item.hashtags,
                    locale: ctx.locale,
                    provider: "appleFM",
                    emphasis: item.emphasis
                )
            }
            let clean = ScriptSanitizer.sanitize(raw, ctx: ctx, provider: "appleFM", count: count)
            guard !clean.isEmpty else { throw DirectorError.invalidOutput }
            return clean
        } catch let error as DirectorError {
            throw error
        } catch {
            throw DirectorError.invalidOutput
        }
    }
}
#endif
