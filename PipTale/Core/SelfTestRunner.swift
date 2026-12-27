import Foundation
import AVFoundation
import os

#if DEBUG
enum SelfTestRunner {
    private static let logger = Logger(subsystem: "com.zzoutuo.PipTale", category: "selftest")

    @MainActor
    static func runIfRequested(appState: AppState) async {
        guard ProcessInfo.processInfo.environment["PIPTALE_SELFTEST"] == "1" else { return }
        guard appState.projects.isEmpty else { return }
        var report: [String: Any] = ["startedAt": ISO8601DateFormatter().string(from: Date())]
        let start = Date()

        do {
            await appState.createSampleProject()
            var waited = 0.0
            while appState.analysis != nil && waited < 60 {
                try await Task.sleep(nanoseconds: 150_000_000)
                waited += 0.15
            }
            guard let project = appState.projects.first else {
                report["error"] = "no project created"
                write(report)
                return
            }
            let recordingURL = AppPaths.recordingFile(project.id, name: project.recording.file)
            report["project"] = project.name
            report["recordingExists"] = FileManager.default.fileExists(atPath: recordingURL.path)
            report["analyzedDuration"] = project.recording.duration
            report["events"] = project.eventTrack?.events.map { ["t": $0.t, "x": $0.x, "y": $0.y, "c": $0.confidence] } ?? []
            report["eventCount"] = project.eventTrack?.events.count ?? 0
            report["segments"] = project.sceneGraph?.segments.count ?? 0

            let ctx = ReelPipeline.context(for: project)
            let outcome = await ModelRouter.shared.generate(
                ctx: ctx,
                count: 3,
                purchase: PurchaseManager.shared,
                usage: UsageTracker.shared,
                providers: AIProviderStore.shared,
                cloudEnabled: false
            )
            appState.mutate(id: project.id) { item in
                item.scripts = outcome.scripts
                item.selectedScriptIndex = 0
                item.scriptProvider = outcome.provider
            }
            report["provider"] = outcome.provider
            report["note"] = outcome.note ?? ""
            report["hooks"] = outcome.scripts.map { $0.hook }
            report["lines"] = outcome.scripts.first?.lines ?? []

            guard let updated = appState.project(id: project.id), let script = updated.scripts.first else {
                report["error"] = "no scripts generated"
                write(report)
                return
            }

            let voiceStart = Date()
            let built = await ReelPipeline.buildTimeline(project: updated, script: script, includeAILabel: true)
            report["voiceSeconds"] = Date().timeIntervalSince(voiceStart)
            report["segmentsAudio"] = built.segments.map { ["text": $0.text, "start": $0.start, "end": $0.end, "words": $0.words.count, "file": $0.audioFile] }
            report["timelineDuration"] = built.timeline.duration
            report["clips"] = built.timeline.screenTrack.count
            report["ripples"] = built.timeline.screenTrack.reduce(0) { $0 + $1.ripples.count }
            report["zoomKeys"] = built.timeline.screenTrack.reduce(0) { $0 + $1.zoom.count }
            report["presenterRect"] = built.timeline.presenter.map { [$0.rectX, $0.rectY, $0.rectW, $0.rectH] } ?? []
            report["overlays"] = built.timeline.overlays.map { $0.kind }

            let output = AppPaths.root.appendingPathComponent("selftest.mp4")
            let options = RenderOptions(
                preset: ReelRenderer.previewPreset,
                watermark: true,
                includeAILabel: true,
                outputURL: output,
                projectDir: AppPaths.projectDirectory(project.id),
                avatarImage: ReelPipeline.avatarImage(for: updated),
                recordingURL: recordingURL
            )
            let renderStart = Date()
            try await ReelRenderer.render(timeline: built.timeline, options: options) { _ in }
            report["renderSeconds"] = Date().timeIntervalSince(renderStart)
            report["outputExists"] = FileManager.default.fileExists(atPath: output.path)
            if let attrs = try? FileManager.default.attributesOfItem(atPath: output.path), let size = attrs[.size] as? Int {
                report["outputBytes"] = size
            }
            let asset = AVURLAsset(url: output)
            let duration = (try? await asset.load(.duration).seconds) ?? 0
            let tracks = try? await asset.loadTracks(withMediaType: .video)
            report["outputDuration"] = duration
            report["outputVideoTracks"] = tracks?.count ?? 0
            let audioTracks = try? await asset.loadTracks(withMediaType: .audio)
            report["outputAudioTracks"] = audioTracks?.count ?? 0
            if let track = tracks?.first {
                let size = try? await track.load(.naturalSize)
                report["outputSize"] = [Int(size?.width ?? 0), Int(size?.height ?? 0)]
            }

            let studio = StudioViewModel(projectID: project.id)
            await studio.export(preset: .compact720, includeAILabel: true, appState: appState)
            report["exportVariant"] = studio.exportedVariant?.id ?? ""
            report["exportError"] = studio.errorMessage ?? ""
            report["exportQuotaMessage"] = studio.quotaMessage ?? ""
            if let variant = studio.exportedVariant {
                let exportedURL = AppPaths.exportsDirectory(project.id).appendingPathComponent(variant.outputFile)
                report["exportFileExists"] = FileManager.default.fileExists(atPath: exportedURL.path)
                let exportAsset = AVURLAsset(url: exportedURL)
                report["exportDuration"] = (try? await exportAsset.load(.duration).seconds) ?? 0
                report["exportAudioTracks"] = (try? await exportAsset.loadTracks(withMediaType: .audio).count) ?? 0
                report["exportVideoTracks"] = (try? await exportAsset.loadTracks(withMediaType: .video).count) ?? 0
            }
            report["projectExports"] = appState.project(id: project.id)?.exports.count ?? 0
            report["exportsToday"] = UsageTracker.shared.exportsToday

            report["totalSeconds"] = Date().timeIntervalSince(start)
            report["ok"] = true
        } catch {
            report["error"] = "\(error)"
            report["ok"] = false
        }
        write(report)
    }

    private static func write(_ report: [String: Any]) {
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: AppPaths.root.appendingPathComponent("selftest_report.json"), options: .atomic)
        }
        logger.info("selftest finished")
    }
}
#endif
