import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var purchase: PurchaseManager
    @AppStorage(SettingsKeys.cloudDirector) private var cloudDirector = false
    @AppStorage(SettingsKeys.includeAILabel) private var includeAILabel = true
    @AppStorage(SettingsKeys.writeVariantID) private var writeVariantID = true
    @State private var cacheCleared = false

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        return "Version \(version) (\(build))"
    }

    private var appleIntelligenceStatus: String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return AppleFoundationDirector.isAvailable ? String(localized: "Available") : String(localized: "Not available on this device")
        }
        #endif
        return String(localized: "Not available on this device")
    }

    var body: some View {
        List {
            Section {
                HStack {
                    Image(systemName: purchase.isPro ? "sparkles" : "bolt.fill")
                        .foregroundStyle(Theme.accentFill)
                    Text("Current plan")
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Text(purchase.planTitle)
                        .foregroundStyle(Theme.textSecondary)
                }
                if !purchase.isPro {
                    Button {
                        appState.path.append(.paywall)
                    } label: {
                        Label("Upgrade to Pro", systemImage: "crown.fill")
                            .foregroundStyle(Theme.accentFill)
                    }
                }
                Button {
                    Task { await purchase.restore() }
                } label: {
                    Label("Restore Purchases", systemImage: "arrow.clockwise")
                        .foregroundStyle(Theme.textPrimary)
                }
                Link(destination: AppLinks.manageSubscriptions) {
                    Label("Manage Subscription", systemImage: "creditcard")
                        .foregroundStyle(Theme.textPrimary)
                }
            } header: {
                Text("Subscription")
            }

            Section {
                HStack {
                    Label("On-device AI", systemImage: "cpu")
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Text(appleIntelligenceStatus)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.textSecondary)
                }
                if purchase.canUseHostedGLM {
                    Toggle(isOn: $cloudDirector) {
                        Label("Cloud Director", systemImage: "cloud.fill")
                            .foregroundStyle(Theme.textPrimary)
                    }
                    .tint(Theme.accentFill)
                } else {
                    Button {
                        appState.path.append(.paywall)
                    } label: {
                        HStack {
                            Label("Cloud Director", systemImage: "cloud.fill")
                                .foregroundStyle(Theme.textPrimary)
                            Spacer()
                            Image(systemName: "lock.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.textSecondary)
                            Text("Subscription")
                                .font(Theme.captionFont)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
                NavigationLink {
                    BYOProvidersView()
                } label: {
                    Label("Your own AI models", systemImage: "slider.horizontal.3")
                        .foregroundStyle(Theme.textPrimary)
                }
            } header: {
                Text("AI")
            } footer: {
                Text("When Cloud Director is on, your app details are sent to the cloud to write sharper hooks. Your recordings never leave your iPhone.")
            }

            Section {
                Toggle(isOn: $includeAILabel) {
                    Label("Add AI-generated label", systemImage: "tag")
                        .foregroundStyle(Theme.textPrimary)
                }
                .tint(Theme.accentFill)
                Toggle(isOn: $writeVariantID) {
                    Label("Write variant ID in filename", systemImage: "number")
                        .foregroundStyle(Theme.textPrimary)
                }
                .tint(Theme.accentFill)
            } header: {
                Text("Export")
            } footer: {
                Text("Videos include an AI-generated label by default.")
            }

            Section {
                Button {
                    AppPaths.clearCache()
                    cacheCleared = true
                } label: {
                    Label("Clear cache", systemImage: "trash")
                        .foregroundStyle(Theme.textPrimary)
                }
                if cacheCleared {
                    Text("Cache cleared. Your projects stay safe.")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.textSecondary)
                }
            } header: {
                Text("Storage")
            }

            Section {
                NavigationLink {
                    ContactSupportView()
                } label: {
                    Label("Contact Support", systemImage: "envelope.fill")
                        .foregroundStyle(Theme.textPrimary)
                }
                .accessibilityIdentifier("contactSupportLink")
                Link(destination: AppLinks.support) {
                    Label("Help Center", systemImage: "questionmark.circle")
                        .foregroundStyle(Theme.textPrimary)
                }
            } header: {
                Text("Support")
            }

            Section {
                Link(destination: AppLinks.privacy) {
                    Label("Privacy Policy", systemImage: "hand.raised.fill")
                        .foregroundStyle(Theme.textPrimary)
                }
                Link(destination: AppLinks.terms) {
                    Label("Terms of Use", systemImage: "doc.text.fill")
                        .foregroundStyle(Theme.textPrimary)
                }
            } header: {
                Text("Legal")
            }

            Section {
                HStack {
                    Spacer()
                    Text("PipTale · \(appVersion)")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(Text("Settings"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
