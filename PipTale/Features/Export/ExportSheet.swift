import SwiftUI
import Photos
import UIKit

enum PhotoSaver {
    static func save(videoAt url: URL) async -> String? {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            return String(localized: "Allow Photos access in Settings to save videos.")
        }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }
            return nil
        } catch {
            return String(localized: "Could not save to Photos. Please try again.")
        }
    }
}

struct ExportSheet: View {
    @ObservedObject var model: StudioViewModel
    let projectID: UUID
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var purchase: PurchaseManager
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKeys.includeAILabel) private var includeAILabel = true
    @State private var selectedPreset: ExportPreset = .compact720
    @State private var notice: String?
    @State private var copied = false

    private let presets: [ExportPreset] = [.tiktok1080, .appStorePreview, .compact720]

    var body: some View {
        NavigationStack {
            Group {
                if model.isExporting {
                    exportingView
                } else if let variant = model.exportedVariant {
                    resultView(variant)
                } else {
                    optionsView
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text("Export"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .onAppear {
            if purchase.isPro {
                selectedPreset = .tiktok1080
            } else {
                selectedPreset = .compact720
            }
        }
    }

    private var optionsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Preset")
                    .font(Theme.headlineFont)
                    .foregroundStyle(Theme.textPrimary)
                ForEach(presets) { preset in
                    presetRow(preset)
                }
                Toggle(isOn: $includeAILabel) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Add AI-generated label")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.textPrimary)
                        Text("Recommended. Platforms require AI disclosure.")
                            .font(Theme.captionFont)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .tint(Theme.accentFill)
                .card(padding: 14)

                if !purchase.isPro {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "drop.fill").foregroundStyle(Theme.amber)
                            Text("Free exports include a small watermark.")
                                .font(Theme.captionFont)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        Text("Exports left today: \(UsageTracker.shared.remainingFreeExports)")
                            .font(Theme.captionFont)
                            .foregroundStyle(Theme.textSecondary)
                        Button {
                            dismiss()
                            appState.path.append(.paywall)
                        } label: {
                            Text("Remove watermark with Pro")
                                .font(Theme.captionFont.weight(.semibold))
                                .foregroundStyle(Theme.accentFill)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(padding: 14)
                }

                if let message = model.quotaMessage {
                    Text(message)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.danger)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let notice {
                    Text(notice)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.amber)
                }
            }
            .padding(20)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                Task {
                    await model.export(preset: selectedPreset, includeAILabel: includeAILabel, appState: appState)
                }
            } label: {
                Label("Export", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!canExportSelected || !UsageTracker.shared.canExport(isPro: purchase.isPro))
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
        }
    }

    private var canExportSelected: Bool {
        let locked = isLocked(selectedPreset)
        return !locked && blockingIssues.isEmpty
    }

    private var blockingIssues: [ExportIssue] {
        model.validatePreset(selectedPreset, appState: appState).filter { !$0.autoFixable }
    }

    private func isLocked(_ preset: ExportPreset) -> Bool {
        preset.name != "compact720" && !purchase.isPro
    }

    private func presetRow(_ preset: ExportPreset) -> some View {
        let locked = isLocked(preset)
        let selected = selectedPreset == preset
        let issues = model.validatePreset(preset, appState: appState)
        return Button {
            if locked {
                dismiss()
                appState.path.append(.paywall)
            } else {
                selectedPreset = preset
                notice = issues.first(where: { $0.autoFixable })?.message
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(selected ? Theme.accentFill : Theme.textSecondary)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(presetTitle(preset))
                            .font(Theme.headlineFont)
                            .foregroundStyle(Theme.textPrimary)
                        if locked {
                            HStack(spacing: 3) {
                                Image(systemName: "lock.fill").font(.system(size: 9, weight: .bold))
                                Text("Pro")
                            }
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.accentInk)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Theme.accentFill, in: Capsule())
                        }
                    }
                    Text("\(preset.width)×\(preset.height) · \(preset.fps) fps · H.264")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.textSecondary)
                    if let issue = issues.first(where: { !$0.autoFixable }) {
                        Text(issue.message)
                            .font(Theme.captionFont)
                            .foregroundStyle(Theme.danger)
                    } else if preset.name == "appStorePreview" {
                        Text("15–30 s · ≤30 fps · H.264 · ≤500 MB")
                            .font(Theme.captionFont)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                Spacer()
            }
            .card(padding: 14)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .stroke(selected ? Theme.accentFill : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("preset-\(preset.name)")
    }

    private func presetTitle(_ preset: ExportPreset) -> String {
        switch preset.name {
        case "tiktok1080": return String(localized: "TikTok / Reels / Shorts")
        case "appStorePreview": return String(localized: "App Store Preview")
        default: return String(localized: "Compact 720p")
        }
    }

    private var exportingView: some View {
        VStack(spacing: 18) {
            Spacer()
            Image("PipMascot")
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
            Text("Rendering…")
                .font(Theme.sectionFont)
                .foregroundStyle(Theme.textPrimary)
            ProgressView(value: min(max(model.exportProgress, 0), 1))
                .tint(Theme.accentFill)
                .frame(width: 220)
            Text("\(Int(model.exportProgress * 100))%")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.textSecondary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func resultView(_ variant: Variant) -> some View {
        let project = appState.project(id: projectID)
        let url = AppPaths.exportsDirectory(projectID).appendingPathComponent(variant.outputFile)
        return ScrollView {
            VStack(spacing: 16) {
                Image("PipMascot")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                Text("Done. Go get those installs.")
                    .font(Theme.sectionFont)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.center)
                Text(variant.id)
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.textSecondary)
                if let fix = model.exportIssues.first(where: { $0.autoFixable }) {
                    Text(fix.message)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.amber)
                        .multilineTextAlignment(.center)
                }
                if !purchase.isPro {
                    Text("Watermark included on free exports.")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.textSecondary)
                }
                VStack(spacing: 10) {
                    ShareLink(item: url) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(Theme.headlineFont)
                            .foregroundStyle(Theme.accentInk)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 14)
                            .frame(maxWidth: .infinity)
                            .background(Theme.accentFill, in: Capsule())
                    }
                    Button {
                        Task {
                            let failure = await PhotoSaver.save(videoAt: url)
                            notice = failure ?? String(localized: "Saved to Photos.")
                        }
                    } label: {
                        Label("Save to Photos", systemImage: "photo.badge.plus")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    Button {
                        if let project {
                            UIPasteboard.general.string = model.copyCaption(for: project)
                            copied = true
                        }
                    } label: {
                        Label(copied ? "Copied caption + hashtags" : "Copy caption & hashtags", systemImage: copied ? "checkmark" : "doc.on.doc")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
                if let notice {
                    Text(notice)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.textSecondary)
                }
                Button {
                    dismiss()
                } label: {
                    Text("Done")
                        .font(Theme.headlineFont)
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
            }
            .padding(20)
        }
    }
}
