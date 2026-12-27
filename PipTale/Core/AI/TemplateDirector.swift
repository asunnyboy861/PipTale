import Foundation

struct TemplateDirector: DirectorProvider {
    let name = "template"

    static let hooks: [String] = [
        "I deleted 12 apps and kept only this one.",
        "POV: your app finally looks like this.",
        "Stop posting boring screen recordings.",
        "This took 30 seconds. Watch.",
        "Nobody talks about this {app} trick.",
        "If you build apps, save this.",
        "Your {app} demo in 15 seconds.",
        "Three taps. That's the whole app.",
        "The laziest way to use {app}.",
        "Wait for the last screen.",
        "Apps that feel illegal to know: {app}.",
        "This is why {app} is on my home screen.",
        "From boring demo to scroll-stopper.",
        "Real screen recording. Zero edits.",
        "Watch {app} do the thing.",
        "The demo I wish every indie app had.",
        "Not an ad. Just a really clean app.",
        "No camera. No edits. Just your app.",
        "Saw this {app} screen and had to share.",
        "Your app deserves a better demo."
    ]

    static let fillerLines: [String] = [
        "Tap once and you're in.",
        "Everything updates instantly.",
        "No setup. No clutter.",
        "Watch how fast this is.",
        "One screen does it all.",
        "Clean, fast, and simple."
    ]

    static let ctas: [String] = [
        "Free on the App Store. Link in bio.",
        "Try {app} today.",
        "Download {app} — link in bio.",
        "Grab it on the App Store."
    ]

    func generateScripts(_ ctx: ScriptContext, count: Int) async throws -> [ReelScript] {
        Self.scripts(ctx: ctx, count: count)
    }

    static func scripts(ctx: ScriptContext, count: Int) -> [ReelScript] {
        let stable = ctx.appName.lowercased().unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        let seed = (stable + ctx.tapCount) % max(hooks.count, 1)
        var result: [ReelScript] = []
        for offset in 0..<(hooks.count) {
            if result.count >= count { break }
            let index = (seed + offset * 3) % hooks.count
            let template = hooks[index]
            let hook = fill(template, ctx: ctx)
            var lines: [String] = []
            let pitch = ctx.oneLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if !pitch.isEmpty {
                lines.append(pitch)
            } else {
                lines.append("Meet \(ctx.displayAppName).")
            }
            for fact in ctx.facts.prefix(2) {
                let trimmed = fact.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { lines.append(trimmed) }
            }
            var fillerIndex = (seed + offset) % fillerLines.count
            while lines.count < 3 {
                let line = fillerLines[fillerIndex % fillerLines.count]
                if !lines.contains(line) { lines.append(line) }
                fillerIndex += 1
                if fillerIndex > seed + offset + fillerLines.count { break }
            }
            lines = Array(lines.prefix(4))
            let cta = fill(ctas[(seed + offset) % ctas.count], ctx: ctx)
            let caption = ([hook, pitch].filter { !$0.isEmpty }).joined(separator: " ")
            var script = ReelScript(
                hook: hook,
                lines: lines,
                cta: cta,
                captionText: caption,
                hashtags: ["indiedev", "iosdev", "appstore"],
                locale: ctx.locale,
                provider: "template",
                emphasis: []
            )
            script.lines = lines
            result.append(script)
        }
        return result
    }

    private static func fill(_ template: String, ctx: ScriptContext) -> String {
        template.replacingOccurrences(of: "{app}", with: ctx.displayAppName)
    }
}
