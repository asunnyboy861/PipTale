import Foundation
import SwiftUI

struct VariantRequest: Hashable {
    var scriptIndex: Int
    var captionStyle: String
}

@MainActor
final class StudioViewModel: ObservableObject {
    let projectID: UUID

    @Published var previewURL: URL?
    @Published var previewNonce = 0
    @Published var isRendering = false
    @Published var progress: Double = 0
    @Published var errorMessage: String?
    @Published var timeline: Timeline?

    @Published var isExporting = false
    @Published var exportProgress: Double = 0
    @Published var exportedVariant: Variant?
    @Published var exportIssues: [ExportIssue] = []

    @Published var isBuildingVariants = false
    @Published var variantProgress: Double = 0
    @Published var generatedVariants: [Variant] = []

    @Published var quotaMessage: String?

    private var renderTask: Task<Void, Never>?
    private var debounceTask: Task<Void, Never>?

    init(projectID: UUID) {
        self.projectID = projectID
    }

    func schedulePreview(appState: AppState) {
        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            await self?.renderPreview(appState: appState)
        }
    }

    func renderPreview(appState: AppState) async {
        guard let project = appState.project(id: projectID), let script = ReelPipeline.selectedScript(for: project) else {
            errorMessage = String(localized: "Pick a hook first.")
            return
        }
        renderTask?.cancel()
        let previous = renderTask
        let task = Task { [weak self] in
            _ = previous
            guard let self else { return }
            await MainActor.run {
                self.isRendering = true
                self.progress = 0
                self.errorMessage = nil
            }
            let built = await ReelPipeline.buildTimeline(project: project, script: script, includeAILabel: true)
            if Task.isCancelled { return }
            let output = AppPaths.projectDirectory(self.projectID).appendingPathComponent("preview.mp4")
            let options = RenderOptions(
                preset: ReelRenderer.previewPreset,
                watermark: !PurchaseManager.shared.isPro,
                includeAILabel: true,
                outputURL: output,
                projectDir: AppPaths.projectDirectory(self.projectID),
                avatarImage: ReelPipeline.avatarImage(for: project),
                recordingURL: ReelPipeline.recordingURL(for: project)
            )
            do {
                try await ReelRenderer.render(timeline: built.timeline, options: options) { value in
                    Task { @MainActor in
                        if self.renderTask?.isCancelled == false {
                            self.progress = value
                        }
                    }
                }
                if Task.isCancelled { return }
                await MainActor.run {
                    self.timeline = built.timeline
                    self.previewURL = output
                    self.previewNonce += 1
                    self.isRendering = false
                    self.progress = 1
                    appState.mutate(id: self.projectID) { $0.renderedTimeline = built.timeline }
                }
            } catch {
                if Task.isCancelled { return }
                if case ReelRenderError.cancelled = error { return }
                await MainActor.run {
                    self.isRendering = false
                    self.errorMessage = (error as? LocalizedError)?.errorDescription ?? String(localized: "Preview failed. Tap to try again.")
                }
            }
        }
        renderTask = task
        await task.value
    }

    func cancelPreview() {
        renderTask?.cancel()
        debounceTask?.cancel()
        isRendering = false
    }

    func validatePreset(_ preset: ExportPreset, appState: AppState) -> [ExportIssue] {
        guard let project = appState.project(id: projectID), let script = ReelPipeline.selectedScript(for: project) else { return [] }
        return ExportValidator.validate(duration: estimateDuration(script: script), preset: preset)
    }

    private func estimateDuration(script: ReelScript) -> Double {
        let texts = [script.hook] + script.lines + [script.cta]
        let total = texts.reduce(0.0) { $0 + VoiceEngine.estimatedDuration(text: $1) + VoiceEngine.gapBetweenSegments }
        return max(total + 0.35, 3.0)
    }

    func export(preset: ExportPreset, includeAILabel: Bool, appState: AppState) async {
        guard let project = appState.project(id: projectID), let script = ReelPipeline.selectedScript(for: project) else {
            errorMessage = String(localized: "Pick a hook first.")
            return
        }
        let purchase = PurchaseManager.shared
        let usage = UsageTracker.shared
        guard usage.canExport(isPro: purchase.isPro) else {
            quotaMessage = String(localized: "You've reached today's 3 free exports. Come back tomorrow or go Pro for unlimited exports.")
            return
        }
        quotaMessage = nil
        let built = await ReelPipeline.buildTimeline(project: project, script: script, includeAILabel: includeAILabel)
        let issues = ExportValidator.validate(duration: built.timeline.duration, preset: preset)
        exportIssues = issues
        if issues.contains(where: { !$0.autoFixable }) {
            return
        }
        isExporting = true
        exportProgress = 0
        exportedVariant = nil
        let variantIndex = project.exports.count
        let variantID = ReelPipeline.makeVariantID(project: project, index: variantIndex)
        let fileName = "\(variantID).mp4"
        let output = AppPaths.exportsDirectory(projectID).appendingPathComponent(fileName)
        let options = RenderOptions(
            preset: preset,
            watermark: !purchase.isPro,
            includeAILabel: includeAILabel,
            outputURL: output,
            projectDir: AppPaths.projectDirectory(projectID),
            avatarImage: ReelPipeline.avatarImage(for: project),
            recordingURL: ReelPipeline.recordingURL(for: project)
        )
        do {
            try await ReelRenderer.render(timeline: built.timeline, options: options) { value in
                Task { @MainActor in self.exportProgress = value }
            }
            let variant = Variant(id: variantID, hookIndex: project.selectedScriptIndex, captionStyle: project.captionStyle, outputFile: fileName, presetName: preset.name)
            usage.recordExport()
            appState.mutate(id: projectID) { $0.exports.append(variant) }
            exportedVariant = variant
            isExporting = false
            exportProgress = 1
        } catch {
            isExporting = false
            errorMessage = (error as? LocalizedError)?.errorDescription ?? String(localized: "Export failed. Please try again.")
        }
    }

    func generateVariants(_ requests: [VariantRequest], appState: AppState) async {
        guard !requests.isEmpty else { return }
        isBuildingVariants = true
        variantProgress = 0
        generatedVariants = []
        var made: [Variant] = []
        let preset = ExportPreset.tiktok1080
        let total = Double(requests.count)
        for (index, request) in requests.enumerated() {
            if Task.isCancelled { break }
            guard let latest = appState.project(id: projectID), latest.scripts.indices.contains(request.scriptIndex) else { continue }
            var variantProject = latest
            variantProject.selectedScriptIndex = request.scriptIndex
            variantProject.captionStyle = request.captionStyle
            let script = latest.scripts[request.scriptIndex]
            let built = await ReelPipeline.buildTimeline(project: variantProject, script: script, includeAILabel: true)
            let variantID = ReelPipeline.makeVariantID(project: latest, index: latest.exports.count + made.count)
            let fileName = "\(variantID).mp4"
            let output = AppPaths.exportsDirectory(projectID).appendingPathComponent(fileName)
            let options = RenderOptions(
                preset: preset,
                watermark: !PurchaseManager.shared.isPro,
                includeAILabel: true,
                outputURL: output,
                projectDir: AppPaths.projectDirectory(projectID),
                avatarImage: ReelPipeline.avatarImage(for: variantProject),
                recordingURL: ReelPipeline.recordingURL(for: variantProject)
            )
            do {
                try await ReelRenderer.render(timeline: built.timeline, options: options) { value in
                    Task { @MainActor in self.variantProgress = (Double(index) + value) / total }
                }
                let variant = Variant(id: variantID, hookIndex: request.scriptIndex, captionStyle: request.captionStyle, outputFile: fileName, presetName: preset.name)
                made.append(variant)
                appState.mutate(id: projectID) { $0.exports.append(variant) }
            } catch {
                if Task.isCancelled { break }
                errorMessage = (error as? LocalizedError)?.errorDescription ?? String(localized: "Export failed. Please try again.")
                break
            }
        }
        generatedVariants = made
        isBuildingVariants = false
        variantProgress = 1
    }

    func copyCaption(for project: ReelProject) -> String {
        guard let script = ReelPipeline.selectedScript(for: project) else { return "" }
        let tags = script.hashtags.map { "#\($0)" }.joined(separator: " ")
        return [script.captionText, tags].filter { !$0.isEmpty }.joined(separator: "\n\n")
    }
}
