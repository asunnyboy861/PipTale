import SwiftUI

@MainActor
final class DirectorViewModel: ObservableObject {
    let projectID: UUID
    @Published var scripts: [ReelScript] = []
    @Published var selectedIndex: Int = 0
    @Published var isGenerating = false
    @Published var note: String?
    @Published var provider: String = "template"
    @Published var appName: String = ""
    @Published var oneLine: String = ""
    @Published var factsText: String = ""
    @Published var previewingIndex: Int?
    @Published var hasLoaded = false

    private var generationTask: Task<Void, Never>?

    init(projectID: UUID) {
        self.projectID = projectID
    }

    func load(appState: AppState) {
        guard !hasLoaded, let project = appState.project(id: projectID) else { return }
        hasLoaded = true
        appName = project.appName
        oneLine = project.oneLine
        factsText = project.facts.joined(separator: "\n")
        scripts = project.scripts
        selectedIndex = project.selectedScriptIndex
        provider = project.scriptProvider
        if scripts.isEmpty {
            regenerate(appState: appState)
        }
    }

    func regenerate(appState: AppState) {
        generationTask?.cancel()
        let trimmedName = appName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPitch = oneLine.trimmingCharacters(in: .whitespacesAndNewlines)
        let facts = factsText
            .split(whereSeparator: { $0 == "\n" || $0 == "," })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        appState.mutate(id: projectID) { project in
            project.appName = trimmedName
            project.oneLine = trimmedPitch
            project.facts = facts
        }
        guard let project = appState.project(id: projectID) else { return }
        let context = ReelPipeline.context(for: project)
        isGenerating = true
        note = nil
        generationTask = Task { [weak self] in
            let outcome = await ModelRouter.shared.generate(
                ctx: context,
                count: 3,
                purchase: PurchaseManager.shared,
                usage: UsageTracker.shared,
                providers: AIProviderStore.shared,
                cloudEnabled: CloudDirectorSettings.isEnabled
            )
            guard let self, !Task.isCancelled else { return }
            self.isGenerating = false
            self.scripts = outcome.scripts
            self.selectedIndex = 0
            self.provider = outcome.provider
            self.note = outcome.note
            appState.mutate(id: self.projectID) { project in
                project.scripts = outcome.scripts
                project.selectedScriptIndex = 0
                project.scriptProvider = outcome.provider
            }
        }
    }

    func select(_ index: Int, appState: AppState) {
        guard scripts.indices.contains(index) else { return }
        selectedIndex = index
        appState.mutate(id: projectID) { $0.selectedScriptIndex = index }
    }

    func previewVoice(index: Int) {
        guard scripts.indices.contains(index) else { return }
        if previewingIndex == index {
            VoiceEngine.shared.stopPreview()
            previewingIndex = nil
            return
        }
        previewingIndex = index
        VoiceEngine.shared.previewSpeech(text: scripts[index].hook, rate: 0.5)
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            await MainActor.run {
                if self?.previewingIndex == index {
                    self?.previewingIndex = nil
                }
            }
        }
    }

    func providerLabel(_ provider: String) -> String {
        switch provider {
        case "appleFM":
            return String(localized: "On-device")
        case "glm":
            return String(localized: "Cloud")
        case "template":
            return String(localized: "Template")
        default:
            return provider.hasPrefix("byo") ? String(localized: "Cloud") : String(localized: "Template")
        }
    }
}

struct DirectorView: View {
    let projectID: UUID
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var purchase: PurchaseManager
    @StateObject private var model: DirectorViewModel
    @State private var showDetails = false

    init(projectID: UUID) {
        self.projectID = projectID
        _model = StateObject(wrappedValue: DirectorViewModel(projectID: projectID))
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
        .navigationTitle(Text("Pick your hook"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { model.load(appState: appState) }
        .onDisappear { VoiceEngine.shared.stopPreview() }
    }

    private func content(_ project: ReelProject) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                summaryCard(project)
                detailsCard
                hooksSection
                optionsSection(project)
                if let note = model.note {
                    noteBanner(note)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                Button {
                    appState.path.append(.studio(projectID))
                } label: {
                    Label("Make it", systemImage: "wand.and.stars")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.scripts.isEmpty || model.isGenerating)
                .accessibilityIdentifier("makeItButton")
                Button {
                    model.regenerate(appState: appState)
                } label: {
                    Label("Regenerate hooks", systemImage: "arrow.clockwise")
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(model.isGenerating)
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background(.ultraThinMaterial)
        }
    }

    private func summaryCard(_ project: ReelProject) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Step 2 of 3: Pick your hook")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.textSecondary)
            Text(project.name)
                .font(Theme.sectionFont)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
            HStack(spacing: 8) {
                chip(icon: "hand.tap.fill", text: Text("Taps: \(project.eventTrack?.events.count ?? 0)"))
                chip(icon: "clock.fill", text: Text("\(Int(project.recording.duration.rounded()))s"))
                chip(icon: model.provider == "template" ? "square.stack.3d.up.fill" : "sparkles", text: Text(model.providerLabel(model.provider)))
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

    private var detailsCard: some View {
        DisclosureGroup(isExpanded: $showDetails) {
            VStack(alignment: .leading, spacing: 12) {
                TextField("App name", text: $model.appName)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                TextField("One-line pitch", text: $model.oneLine)
                    .textFieldStyle(.roundedBorder)
                TextField("Facts (one per line)", text: $model.factsText, axis: .vertical)
                    .lineLimit(3...5)
                    .textFieldStyle(.roundedBorder)
                Button {
                    model.regenerate(appState: appState)
                } label: {
                    Label("Update hooks", systemImage: "arrow.clockwise")
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(model.isGenerating)
            }
            .padding(.top, 10)
        } label: {
            Label("App details", systemImage: "square.and.pencil")
                .font(Theme.headlineFont)
                .foregroundStyle(Theme.textPrimary)
        }
        .tint(Theme.accentFill)
        .card()
    }

    private var hooksSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Hooks")
                    .font(Theme.sectionFont)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                if model.isGenerating {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        Text("Writing 3 hooks…")
                            .font(Theme.captionFont)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            if model.scripts.isEmpty && !model.isGenerating {
                Text("No hooks yet. Tap Regenerate hooks.")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.textSecondary)
            }
            ForEach(Array(model.scripts.enumerated()), id: \.element.id) { index, script in
                HookCard(
                    script: script,
                    providerText: model.providerLabel(script.provider),
                    isSelected: model.selectedIndex == index,
                    isPreviewing: model.previewingIndex == index,
                    onSelect: { model.select(index, appState: appState) },
                    onPreview: { model.previewVoice(index: index) }
                )
                .accessibilityIdentifier("hookCard\(index)")
            }
            if !purchase.isPro {
                Button {
                    appState.path.append(.paywall)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                        Text("More hooks with Pro")
                        Spacer()
                        Image(systemName: "chevron.right")
                    }
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.accentFill)
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private func optionsSection(_ project: ReelProject) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Template")
                    .font(Theme.headlineFont)
                    .foregroundStyle(Theme.textPrimary)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(VisualTemplate.allCases, id: \.self) { template in
                        let locked = template.isPro && !purchase.isPro
                        Button {
                            if locked {
                                appState.path.append(.paywall)
                            } else {
                                appState.mutate(id: project.id) { $0.visualTemplate = template.rawValue }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(template.rawValue.capitalized)
                                if locked {
                                    Image(systemName: "lock.fill").font(.system(size: 9, weight: .bold))
                                }
                            }
                            .font(Theme.captionFont.weight(.semibold))
                            .foregroundStyle(project.visualTemplate == template.rawValue ? Theme.accentInk : Theme.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                            .background(project.visualTemplate == template.rawValue ? Theme.accentFill : Theme.surface2, in: Capsule())
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 8) {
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
                            .padding(.horizontal, 8)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                            .background(project.captionStyle == style.rawValue ? Theme.accentFill : Theme.surface2, in: Capsule())
                        }
                    }
                }
            }
            Toggle(isOn: Binding(
                get: { appState.project(id: project.id)?.presenterEnabled ?? project.presenterEnabled },
                set: { value in appState.mutate(id: project.id) { $0.presenterEnabled = value } }
            )) {
                Label("Show presenter", systemImage: "person.crop.rectangle")
                    .font(Theme.headlineFont)
                    .foregroundStyle(Theme.textPrimary)
            }
            .tint(Theme.accentFill)
        }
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

    private func noteBanner(_ note: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(Theme.amber)
            Text(note)
                .font(Theme.captionFont)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 12)
    }
}

struct HookCard: View {
    let script: ReelScript
    let providerText: String
    let isSelected: Bool
    let isPreviewing: Bool
    let onSelect: () -> Void
    let onPreview: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button(action: onSelect) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(providerText)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(providerColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(providerColor.opacity(0.15), in: Capsule())
                        Spacer()
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Theme.accentFill)
                        }
                    }
                    Text(script.hook)
                        .font(Theme.headlineFont)
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            Button(action: onPreview) {
                Image(systemName: isPreviewing ? "stop.circle.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Theme.accentFill)
                    .frame(width: 40, height: 40)
            }
            .accessibilityLabel(Text(isPreviewing ? "Stop preview" : "Preview voice"))
        }
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(isSelected ? Theme.accentFill : Theme.border, lineWidth: isSelected ? 2 : 1)
        )
    }

    private var providerColor: Color {
        switch providerText {
        case String(localized: "On-device"): return Theme.accentFill
        case String(localized: "Cloud"): return Theme.amber
        default: return Theme.textSecondary
        }
    }
}
