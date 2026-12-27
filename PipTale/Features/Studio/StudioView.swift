import SwiftUI
import AVFoundation
import UIKit

struct LoopPlayerView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PlayerContainerView {
        let view = PlayerContainerView()
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: PlayerContainerView, context: Context) {
        if uiView.currentURL != url {
            uiView.load(url: url)
        }
    }
}

final class PlayerContainerView: UIView {
    private let playerLayer = AVPlayerLayer()
    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    private(set) var currentURL: URL?

    override init(frame: CGRect) {
        super.init(frame: frame)
        playerLayer.videoGravity = .resizeAspect
        layer.addSublayer(playerLayer)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        playerLayer.videoGravity = .resizeAspect
        layer.addSublayer(playerLayer)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer.frame = bounds
    }

    func load(url: URL) {
        currentURL = url
        let item = AVPlayerItem(url: url)
        let queue = AVQueuePlayer()
        queue.isMuted = false
        looper = AVPlayerLooper(player: queue, templateItem: item)
        playerLayer.player = queue
        player = queue
        queue.play()
    }

    deinit {
        player?.pause()
    }
}

struct StudioView: View {
    let projectID: UUID
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var purchase: PurchaseManager
    @StateObject private var model: StudioViewModel
    @State private var showExport = false
    @State private var showVariants = false

    init(projectID: UUID) {
        self.projectID = projectID
        _model = StateObject(wrappedValue: StudioViewModel(projectID: projectID))
    }

    var body: some View {
        Group {
            if let project = appState.project(id: projectID) {
                content(project)
            } else {
                Text("This reel is no longer available.")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(Text("Studio"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { model.schedulePreview(appState: appState) }
        .onDisappear { model.cancelPreview() }
        .sheet(isPresented: $showExport) {
            ExportSheet(model: model, projectID: projectID)
        }
        .sheet(isPresented: $showVariants) {
            VariantSheet(model: model, projectID: projectID)
        }
        .alert(Text("Something needs attention"), isPresented: errorBinding) {
            Button(role: .cancel) {} label: { Text("OK") }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )
    }

    private func content(_ project: ReelProject) -> some View {
        let trigger = "\(project.captionStyle)|\(project.presenterEnabled)|\(project.presenterCorner.rawValue)|\(project.presenterScale)|\(project.voiceRate)|\(project.selectedScriptIndex)|\(project.visualTemplate)|\(project.avatar.id.uuidString)"
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                previewArea
                infoCard(project)
                presenterCard(project)
                captionsCard(project)
                voiceCard(project)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .onChange(of: trigger) { _, _ in
            model.schedulePreview(appState: appState)
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 10) {
                Button {
                    if purchase.isPro {
                        showVariants = true
                    } else {
                        appState.path.append(.paywall)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.stack.3d.up.fill")
                        Text("Variants")
                        if !purchase.isPro {
                            Image(systemName: "lock.fill").font(.system(size: 10, weight: .bold))
                        }
                    }
                }
                .buttonStyle(SecondaryButtonStyle(fullWidth: false))
                .accessibilityIdentifier("variantsButton")
                Button {
                    showExport = true
                } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("exportButton")
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background(.ultraThinMaterial)
        }
    }

    private var previewArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.black)
            if let url = model.previewURL {
                LoopPlayerView(url: url)
                    .id(model.previewNonce)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            } else {
                VStack(spacing: 10) {
                    Image("PipMascot")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 72, height: 72)
                    Text("Rendering preview…")
                        .font(Theme.captionFont)
                        .foregroundStyle(Color.white.opacity(0.75))
                }
            }
            if model.isRendering {
                VStack(spacing: 10) {
                    ProgressView(value: min(max(model.progress, 0), 1))
                        .tint(Theme.accentFill)
                        .frame(width: 150)
                    Text("Rendering preview…")
                        .font(Theme.captionFont)
                        .foregroundStyle(Color.white.opacity(0.9))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(Color.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .aspectRatio(9.0 / 16.0, contentMode: .fit)
        .frame(maxHeight: 430)
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("studioPreview")
        .onTapGesture {
            if model.previewURL == nil && !model.isRendering {
                model.schedulePreview(appState: appState)
            }
        }
    }

    private func infoCard(_ project: ReelProject) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                chip(icon: "hand.tap.fill", text: Text("Taps: \(project.eventTrack?.events.count ?? 0)"))
                chip(icon: "clock.fill", text: Text("\(Int((model.timeline?.duration ?? project.recording.duration).rounded()))s"))
                chip(icon: "square.stack.3d.up.fill", text: Text(project.visualTemplate.capitalized))
            }
            if let script = ReelPipeline.selectedScript(for: project) {
                Text(script.hook)
                    .font(Theme.headlineFont)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let note = project.analysisNote, note == "noTaps" {
                Text("No taps found — we trimmed the boring parts instead.")
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.amber)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func chip(icon: String, text: Text) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 10, weight: .semibold))
            text.font(Theme.captionFont)
        }
        .foregroundStyle(Theme.textSecondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Theme.surface2, in: Capsule())
    }

    private func presenterCard(_ project: ReelProject) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Presenter")
                .font(Theme.headlineFont)
                .foregroundStyle(Theme.textPrimary)
            Toggle(isOn: Binding(
                get: { appState.project(id: project.id)?.presenterEnabled ?? project.presenterEnabled },
                set: { value in appState.mutate(id: project.id) { $0.presenterEnabled = value } }
            )) {
                Text("Show presenter")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.textPrimary)
            }
            .tint(Theme.accentFill)
            if project.presenterEnabled {
                HStack(spacing: 8) {
                    cornerButton(.topLeft, icon: "arrow.up.left", label: "Top left", project: project)
                    cornerButton(.topRight, icon: "arrow.up.right", label: "Top right", project: project)
                    cornerButton(.bottomLeft, icon: "arrow.down.left", label: "Bottom left", project: project)
                    cornerButton(.bottomRight, icon: "arrow.down.right", label: "Bottom right", project: project)
                }
                HStack(spacing: 10) {
                    Text("Size")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.textSecondary)
                    Slider(value: Binding(
                        get: { appState.project(id: project.id)?.presenterScale ?? project.presenterScale },
                        set: { value in appState.mutate(id: project.id) { $0.presenterScale = value } }
                    ), in: 0.22...0.44)
                    .tint(Theme.accentFill)
                    Text("\(Int(project.presenterScale * 100))%")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 44, alignment: .trailing)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func cornerButton(_ corner: PresenterCorner, icon: String, label: LocalizedStringKey, project: ReelProject) -> some View {
        let selected = project.presenterCorner == corner
        return Button {
            appState.mutate(id: project.id) { $0.presenterCorner = corner }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(selected ? Theme.accentInk : Theme.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(selected ? Theme.accentFill : Theme.surface2, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .accessibilityLabel(Text(label))
    }

    private func captionsCard(_ project: ReelProject) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Captions")
                .font(Theme.headlineFont)
                .foregroundStyle(Theme.textPrimary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(CaptionStyle.allCases, id: \.self) { style in
                    let locked = style.isPro && !purchase.isPro
                    Button {
                        if locked {
                            appState.path.append(.paywall)
                        } else {
                            appState.mutate(id: project.id) { $0.captionStyle = style.rawValue }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(captionStyleTitle(style))
                            if locked {
                                Image(systemName: "lock.fill").font(.system(size: 9, weight: .bold))
                            }
                        }
                        .font(Theme.captionFont.weight(.semibold))
                        .foregroundStyle(project.captionStyle == style.rawValue ? Theme.accentInk : Theme.textPrimary)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background(project.captionStyle == style.rawValue ? Theme.accentFill : Theme.surface2, in: Capsule())
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func voiceCard(_ project: ReelProject) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Voice")
                .font(Theme.headlineFont)
                .foregroundStyle(Theme.textPrimary)
            HStack(spacing: 10) {
                Image(systemName: "tortoise.fill").foregroundStyle(Theme.textSecondary)
                Slider(value: Binding(
                    get: { appState.project(id: project.id)?.voiceRate ?? project.voiceRate },
                    set: { value in appState.mutate(id: project.id) { $0.voiceRate = value } }
                ), in: 0.38...0.58)
                .tint(Theme.accentFill)
                Image(systemName: "hare.fill").foregroundStyle(Theme.textSecondary)
            }
            Text("Voice rate: \(String(format: "%.2f", project.voiceRate / 0.5))x")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func captionStyleTitle(_ style: CaptionStyle) -> String {
        switch style {
        case .clean: return String(localized: "Clean")
        case .bold: return String(localized: "Bold")
        case .pop: return String(localized: "Pop")
        case .karaoke: return String(localized: "Karaoke")
        }
    }
}

struct VariantSheet: View {
    @ObservedObject var model: StudioViewModel
    let projectID: UUID
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var selectedHooks: Set<Int> = []
    @State private var selectedStyles: Set<String> = [CaptionStyle.clean.rawValue, CaptionStyle.bold.rawValue]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let project = appState.project(id: projectID) {
                        Text("Hooks")
                            .font(Theme.headlineFont)
                            .foregroundStyle(Theme.textPrimary)
                        ForEach(Array(project.scripts.enumerated()), id: \.element.id) { index, script in
                            Button {
                                toggleHook(index)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: selectedHooks.contains(index) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(selectedHooks.contains(index) ? Theme.accentFill : Theme.textSecondary)
                                    Text(script.hook)
                                        .font(Theme.bodyFont)
                                        .foregroundStyle(Theme.textPrimary)
                                        .multilineTextAlignment(.leading)
                                    Spacer()
                                }
                                .padding(12)
                                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                        Text("Caption styles")
                            .font(Theme.headlineFont)
                            .foregroundStyle(Theme.textPrimary)
                        HStack(spacing: 8) {
                            ForEach(CaptionStyle.allCases, id: \.self) { style in
                                Button {
                                    toggleStyle(style.rawValue)
                                } label: {
                                    Text(style.rawValue.capitalized)
                                        .font(Theme.captionFont.weight(.semibold))
                                        .foregroundStyle(selectedStyles.contains(style.rawValue) ? Theme.accentInk : Theme.textPrimary)
                                        .padding(.vertical, 10)
                                        .frame(maxWidth: .infinity)
                                        .background(selectedStyles.contains(style.rawValue) ? Theme.accentFill : Theme.surface2, in: Capsule())
                                }
                            }
                        }
                        Text("Variants: \(combinations.count)")
                            .font(Theme.captionFont)
                            .foregroundStyle(Theme.textSecondary)
                        if model.isBuildingVariants {
                            VStack(alignment: .leading, spacing: 8) {
                                ProgressView(value: model.variantProgress)
                                    .tint(Theme.accentFill)
                                Text("Rendering variants…")
                                    .font(Theme.captionFont)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                        if !model.generatedVariants.isEmpty {
                            Text("Done")
                                .font(Theme.headlineFont)
                                .foregroundStyle(Theme.textPrimary)
                            ForEach(model.generatedVariants) { variant in
                                HStack {
                                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.success)
                                    Text(variant.id)
                                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                                        .foregroundStyle(Theme.textPrimary)
                                    Spacer()
                                    let url = AppPaths.exportsDirectory(projectID).appendingPathComponent(variant.outputFile)
                                    ShareLink(item: url) {
                                        Image(systemName: "square.and.arrow.up").foregroundStyle(Theme.accentFill)
                                    }
                                }
                                .padding(12)
                                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text("Make variants"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    guard let project = appState.project(id: projectID) else { return }
                    let scriptCount = project.scripts.count
                    if selectedHooks.isEmpty {
                        selectedHooks = Set(0..<min(scriptCount, 3))
                    }
                    let requests = combinations
                    Task { await model.generateVariants(requests, appState: appState) }
                } label: {
                    Label("Start", systemImage: "play.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.isBuildingVariants || combinations.isEmpty)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
            }
            .onAppear {
                if selectedHooks.isEmpty, let project = appState.project(id: projectID) {
                    selectedHooks = Set(0..<min(project.scripts.count, 3))
                }
            }
        }
    }

    private var combinations: [VariantRequest] {
        let hooks = selectedHooks.sorted()
        let styles = CaptionStyle.allCases.map(\.rawValue).filter { selectedStyles.contains($0) }
        var result: [VariantRequest] = []
        for hook in hooks {
            for style in styles {
                result.append(VariantRequest(scriptIndex: hook, captionStyle: style))
                if result.count >= 12 { return result }
            }
        }
        return result
    }

    private func toggleHook(_ index: Int) {
        if selectedHooks.contains(index) {
            selectedHooks.remove(index)
        } else {
            selectedHooks.insert(index)
        }
    }

    private func toggleStyle(_ style: String) {
        if selectedStyles.contains(style) {
            selectedStyles.remove(style)
        } else {
            selectedStyles.insert(style)
        }
    }
}
