import Foundation

@MainActor
final class ModelRouter {
    static let shared = ModelRouter()

    struct Outcome {
        var scripts: [ReelScript]
        var provider: String
        var note: String?
    }

    func generate(
        ctx: ScriptContext,
        count: Int,
        purchase: PurchaseManager,
        usage: UsageTracker,
        providers: AIProviderStore,
        cloudEnabled: Bool
    ) async -> Outcome {
        var note: String?

        if purchase.canUseBYO, let active = providers.activeConfig() {
            do {
                let scripts = try await BYODirector(config: active.config, apiKey: active.key).generateScripts(ctx, count: count)
                return Outcome(scripts: scripts, provider: "byo:\(active.config.kind.rawValue)", note: nil)
            } catch {
                note = (error as? DirectorError)?.errorDescription ?? error.localizedDescription
            }
        }

        if purchase.canUseHostedGLM && cloudEnabled {
            do {
                let scripts = try await GLMDirector().generateScripts(ctx, count: count)
                return Outcome(scripts: scripts, provider: "glm", note: nil)
            } catch {
                note = (error as? DirectorError)?.errorDescription ?? error.localizedDescription
            }
        }

        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), AppleFoundationDirector.isAvailable {
            if usage.canRunOnDeviceDirector(isPro: purchase.isPro) {
                do {
                    let scripts = try await AppleFoundationDirector().generateScripts(ctx, count: count)
                    usage.recordOnDeviceDirectorRun()
                    return Outcome(scripts: scripts, provider: "appleFM", note: note)
                } catch {
                    note = (error as? DirectorError)?.errorDescription ?? error.localizedDescription
                }
            } else {
                note = String(localized: "You've used today's 20 on-device AI hooks. Using smart templates — or go unlimited with Pro.")
            }
        }
        #endif

        let scripts = TemplateDirector.scripts(ctx: ctx, count: count)
        if note == nil {
            note = String(localized: "On-device AI is off here. Using smart templates.")
        }
        return Outcome(scripts: scripts, provider: "template", note: note)
    }
}
