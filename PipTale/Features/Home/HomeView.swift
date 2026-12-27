import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct VideoTransferable: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent("import-\(UUID().uuidString).\(ext)")
            try? FileManager.default.removeItem(at: copy)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return Self(url: copy)
        }
    }
}

struct HomeView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var purchase: PurchaseManager

    @State private var photoItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var isImporting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                heroCard
                dropZone
                if !appState.projects.isEmpty {
                    recentSection
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(Theme.background.ignoresSafeArea())
        .overlay {
            if let analysis = appState.analysis {
                AnalyzingOverlay(progress: analysis)
            }
        }
        .overlay {
            if isImporting {
                AnalyzingOverlay(progress: AppState.AnalysisProgress(projectID: UUID(), stage: String(localized: "Reading the recording…"), progress: 0.05))
            }
        }
        .alert(Text("Something needs attention"), isPresented: alertBinding) {
            Button(role: .cancel) {} label: { Text("OK") }
        } message: {
            Text(appState.alertMessage ?? "")
        }
        .onChange(of: photoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                isImporting = true
                if let transferable = try? await newItem.loadTransferable(type: VideoTransferable.self) {
                    await appState.importRecording(from: transferable.url)
                }
                isImporting = false
                photoItem = nil
            }
        }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.movie, .mpeg4Movie, .quickTimeMovie]) { result in
            if case .success(let url) = result {
                Task {
                    isImporting = true
                    await appState.importRecording(from: url)
                    isImporting = false
                }
            }
        }
    }

    private var alertBinding: Binding<Bool> {
        Binding(
            get: { appState.alertMessage != nil },
            set: { if !$0 { appState.alertMessage = nil } }
        )
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image("PipMascot")
                .resizable()
                .scaledToFill()
                .frame(width: 42, height: 42)
                .clipShape(Circle())
                .background(Circle().fill(Theme.surface))
                .overlay(Circle().stroke(Theme.border, lineWidth: 1))
            VStack(alignment: .leading, spacing: 1) {
                Text("PipTale")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Text("Your demo, in a reel.")
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                appState.path.append(.paywall)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: purchase.isPro ? "sparkles" : "bolt.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text(purchase.isPro ? "Pro" : "Free")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                }
                .foregroundStyle(purchase.isPro ? Theme.accentInk : Theme.textPrimary)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(purchase.isPro ? Theme.accentFill : Theme.surface, in: Capsule())
                .overlay(Capsule().stroke(Theme.border, lineWidth: purchase.isPro ? 0 : 1))
            }
            .accessibilityIdentifier("planBadge")
            Button {
                appState.path.append(.settings)
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 38, height: 38)
                    .background(Theme.surface, in: Circle())
                    .overlay(Circle().stroke(Theme.border, lineWidth: 1))
            }
            .accessibilityIdentifier("settingsButton")
            .accessibilityLabel(Text("Settings"))
        }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your app deserves a better demo.")
                .font(Theme.titleFont)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Drop a screen recording. We'll find the taps, write the hook, and put a presenter on it.")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 20)
    }

    private var dropZone: some View {
        VStack(spacing: 14) {
            Image("PipMascot")
                .resizable()
                .scaledToFill()
                .frame(width: 96, height: 96)
                .clipShape(Circle())
                .overlay(Circle().stroke(Theme.border, lineWidth: 1))
                .accessibilityHidden(true)
            Text("Drop a screen recording")
                .font(Theme.sectionFont)
                .foregroundStyle(Theme.textPrimary)
            Text("MP4 or MOV — from Photos or Files")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.textSecondary)
            PhotosPicker(selection: $photoItem, matching: .videos) {
                Label("Pick from Photos", systemImage: "photo.on.rectangle.angled")
                    .font(Theme.headlineFont)
                    .foregroundStyle(Theme.accentInk)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity)
                    .background(Theme.accentFill, in: Capsule())
            }
            .accessibilityIdentifier("pickFromPhotos")
            Button {
                showFileImporter = true
            } label: {
                Label("Browse Files", systemImage: "folder")
            }
            .buttonStyle(SecondaryButtonStyle())
            Button {
                Task { await appState.createSampleProject() }
            } label: {
                Label("Try the sample", systemImage: "sparkles")
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("trySample")
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .strokeBorder(Theme.border, style: StrokeStyle(lineWidth: 1.5, dash: [7, 6]))
        )
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent reels")
                .font(Theme.sectionFont)
                .foregroundStyle(Theme.textPrimary)
            ForEach(appState.projects) { project in
                Button {
                    appState.path.append(.director(project.id))
                } label: {
                    ProjectRow(project: project)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button(role: .destructive) {
                        appState.delete(id: project.id)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
        }
    }
}

struct ProjectRow: View {
    let project: ReelProject

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.accentFill.opacity(0.18))
                .frame(width: 52, height: 52)
                .overlay(
                    Image(systemName: "play.rectangle.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Theme.accentFill)
                )
            VStack(alignment: .leading, spacing: 3) {
                Text(project.name)
                    .font(Theme.headlineFont)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text("Taps: \(project.eventTrack?.events.count ?? 0)")
                    Text("·")
                    Text("\(Int(project.recording.duration.rounded()))s")
                    if !project.exports.isEmpty {
                        Text("·")
                        Text("Exports: \(project.exports.count)")
                    }
                }
                .font(Theme.captionFont)
                .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
        }
        .card(padding: 12)
    }
}

struct AnalyzingOverlay: View {
    let progress: AppState.AnalysisProgress

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 16) {
                Image("PipMascot")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 84, height: 84)
                Text(progress.stage)
                    .font(Theme.headlineFont)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.center)
                ProgressView(value: min(max(progress.progress, 0), 1))
                    .tint(Theme.accentFill)
                    .frame(width: 220)
                Text("\(Int(progress.progress * 100))%")
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(28)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Theme.border, lineWidth: 1))
        }
        .transition(.opacity)
        .accessibilityIdentifier("analysisOverlay")
    }
}
