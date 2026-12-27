import SwiftUI

@MainActor
final class AppState: ObservableObject {
    enum Route: Hashable {
        case director(UUID)
        case studio(UUID)
        case settings
        case paywall
    }

    struct AnalysisProgress {
        var projectID: UUID
        var stage: String
        var progress: Double
    }

    @Published var projects: [ReelProject] = []
    @Published var path: [Route] = []
    @Published var analysis: AnalysisProgress?
    @Published var alertMessage: String?

    private let indexURL = AppPaths.root.appendingPathComponent("index.json")

    init() {
        load()
        applyDeepLinkIfNeeded()
    }

    private func load() {
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([ReelProject].self, from: data) else {
            projects = []
            return
        }
        projects = decoded.sorted { $0.updatedAt > $1.updatedAt }
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(projects) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }

    func project(id: UUID) -> ReelProject? {
        projects.first { $0.id == id }
    }

    func save(_ project: ReelProject) {
        var updated = project
        updated.updatedAt = Date()
        if let index = projects.firstIndex(where: { $0.id == project.id }) {
            projects[index] = updated
        } else {
            projects.insert(updated, at: 0)
        }
        projects.sort { $0.updatedAt > $1.updatedAt }
        persist()
    }

    func mutate(id: UUID, _ body: (inout ReelProject) -> Void) {
        guard let index = projects.firstIndex(where: { $0.id == id }) else { return }
        body(&projects[index])
        projects[index].updatedAt = Date()
        projects.sort { $0.updatedAt > $1.updatedAt }
        persist()
    }

    func delete(id: UUID) {
        projects.removeAll { $0.id == id }
        try? FileManager.default.removeItem(at: AppPaths.projectDirectory(id))
        persist()
    }

    func createSampleProject() async {
        guard let source = Bundle.main.url(forResource: "sample_demo", withExtension: "mp4") else {
            alertMessage = String(localized: "The sample clip is missing. Try importing your own recording.")
            return
        }
        let id = UUID()
        do {
            let fileName = try RecordingImporter.copyIntoProject(source: source, projectID: id)
            let probe = try await RecordingImporter.probe(url: AppPaths.recordingFile(id, name: fileName))
            let recording = RecordingAsset(
                file: fileName,
                width: probe.width,
                height: probe.height,
                fps: probe.fps,
                duration: probe.duration,
                hasAudio: probe.hasAudio,
                origin: "sample"
            )
            let project = ReelProject(
                id: id,
                name: String(localized: "Sample reel"),
                isSample: true,
                recording: recording,
                appName: "Habitly",
                oneLine: String(localized: "Build habits that stick."),
                facts: [
                    String(localized: "Track three daily habits on one screen."),
                    String(localized: "See your weekly progress in one tap.")
                ],
                scriptProvider: "template"
            )
            save(project)
            await analyze(projectID: id)
        } catch {
            alertMessage = (error as? LocalizedError)?.errorDescription ?? String(localized: "We couldn't read that recording. Try another video.")
        }
    }

    func importRecording(from sourceURL: URL) async {
        let id = UUID()
        do {
            let fileName = try RecordingImporter.copyIntoProject(source: sourceURL, projectID: id)
            let probe = try await RecordingImporter.probe(url: AppPaths.recordingFile(id, name: fileName))
            let rawName = sourceURL.deletingPathExtension().lastPathComponent
            let name = rawName.isEmpty ? String(localized: "New reel") : rawName
            let recording = RecordingAsset(
                file: fileName,
                width: probe.width,
                height: probe.height,
                fps: probe.fps,
                duration: probe.duration,
                hasAudio: probe.hasAudio,
                origin: "file"
            )
            let project = ReelProject(
                id: id,
                name: name,
                recording: recording,
                appName: "",
                oneLine: "",
                facts: []
            )
            save(project)
            await analyze(projectID: id)
        } catch {
            alertMessage = (error as? LocalizedError)?.errorDescription ?? String(localized: "We couldn't read that recording. Try another video.")
        }
    }

    func analyze(projectID: UUID) async {
        guard let project = project(id: projectID) else { return }
        let url = AppPaths.recordingFile(projectID, name: project.recording.file)
        analysis = AnalysisProgress(projectID: projectID, stage: String(localized: "Reading the recording…"), progress: 0.04)
        do {
            let probe = try await RecordingImporter.probe(url: url)
            analysis?.stage = String(localized: "Finding the taps…")
            analysis?.progress = 0.12
            let motion = try await VideoMotionAnalyzer.analyze(url: url, duration: probe.duration) { [weak self] value in
                Task { @MainActor in
                    self?.analysis?.progress = 0.12 + value * 0.74
                }
            }
            analysis?.stage = String(localized: "Reading the scenes…")
            analysis?.progress = 0.92
            let sceneGraph = SceneAnalyzer.build(samples: motion.samples, duration: probe.duration, events: motion.events)
            let provenance = ["cvDiff": motion.events.count]
            mutate(id: projectID) { item in
                item.recording.width = probe.width
                item.recording.height = probe.height
                item.recording.fps = probe.fps
                item.recording.duration = probe.duration
                item.recording.hasAudio = probe.hasAudio
                item.eventTrack = EventTrack(deviceWidth: probe.width, deviceHeight: probe.height, events: motion.events, provenance: provenance)
                item.sceneGraph = sceneGraph
                item.analysisNote = motion.events.isEmpty ? "noTaps" : nil
            }
            analysis = nil
            if !path.contains(.director(projectID)) {
                path.append(.director(projectID))
            }
        } catch {
            analysis = nil
            alertMessage = (error as? LocalizedError)?.errorDescription ?? String(localized: "We couldn't read that recording. Try another video.")
        }
    }

    private func applyDeepLinkIfNeeded() {
        guard let link = UserDefaults.standard.string(forKey: "PipDeepLink") else { return }
        switch link {
        case "settings":
            path = [.settings]
        case "paywall":
            path = [.paywall]
        case "studio":
            if let first = projects.first {
                path = [.director(first.id), .studio(first.id)]
            }
        default:
            break
        }
    }
}
