import Foundation
import UIKit

enum ReelPipeline {
    static func avatarImage(for project: ReelProject) -> UIImage {
        if !project.avatar.isBuiltIn, let file = project.avatar.file {
            let url = AppPaths.projectDirectory(project.id).appendingPathComponent(file)
            if let image = UIImage(contentsOfFile: url.path) {
                return image
            }
        }
        if let mascot = UIImage(named: "PipMascot") {
            return mascot
        }
        return UIImage()
    }

    static func recordingURL(for project: ReelProject) -> URL {
        AppPaths.recordingFile(project.id, name: project.recording.file)
    }

    static func selectedScript(for project: ReelProject) -> ReelScript? {
        guard !project.scripts.isEmpty else { return nil }
        let index = min(max(project.selectedScriptIndex, 0), project.scripts.count - 1)
        return project.scripts[index]
    }

    static func context(for project: ReelProject) -> ScriptContext {
        ScriptContext(
            appName: project.appName,
            category: "iOS app",
            oneLine: project.oneLine,
            facts: project.facts,
            duration: 20,
            tone: "confident",
            tapCount: project.eventTrack?.events.count ?? 0,
            locale: "en-US"
        )
    }

    static func buildTimeline(
        project: ReelProject,
        script: ReelScript,
        includeAILabel: Bool
    ) async -> (timeline: Timeline, segments: [AudioSegment]) {
        let segments = await VoiceEngine.shared.segments(for: script, rate: project.voiceRate, projectID: project.id)
        let timeline = TimelineBuilder.build(project: project, script: script, segments: segments, includeAILabel: includeAILabel)
        return (timeline, segments)
    }

    static func makeVariantID(project: ReelProject, index: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd"
        let date = formatter.string(from: Date())
        let letter = String(UnicodeScalar(65 + (index % 26))!)
        return "PT-\(date)-\(letter)\(index / 26 == 0 ? "" : "\(index / 26)")"
    }
}
