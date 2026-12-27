import SwiftUI

struct BYOProvidersView: View {
    @EnvironmentObject private var purchase: PurchaseManager
    @StateObject private var store = AIProviderStore.shared
    @State private var editingConfig: BYOProviderConfig?
    @State private var isCreating = false

    var body: some View {
        List {
            if !store.configs.isEmpty {
                Section {
                    ForEach(store.configs) { config in
                        Button {
                            editingConfig = config
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "cpu")
                                    .foregroundStyle(Theme.accentFill)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(config.displayTitle)
                                        .font(Theme.headlineFont)
                                        .foregroundStyle(Theme.textPrimary)
                                    Text("\(config.kind.displayName) · \(config.trimmedModel)")
                                        .font(Theme.captionFont)
                                        .foregroundStyle(Theme.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if store.key(for: config.id) == nil {
                                    Image(systemName: "key.slash")
                                        .foregroundStyle(Theme.amber)
                                }
                            }
                        }
                    }
                    .onDelete { offsets in
                        for index in offsets where store.configs.indices.contains(index) {
                            store.remove(store.configs[index])
                        }
                    }
                } header: {
                    Text("Configured models")
                } footer: {
                    Text("Keys are stored in your Keychain and sent only to the provider you configure. Requests never pass through PipTale servers.")
                }
            }
            Section {
                Button {
                    isCreating = true
                } label: {
                    Label("Add your own model", systemImage: "plus.circle.fill")
                        .foregroundStyle(Theme.accentFill)
                }
                .accessibilityIdentifier("addProviderButton")
            } footer: {
                if !purchase.canUseBYO {
                    Text("Your own AI models unlock with any Pro or Lifetime plan. You can set one up now.")
                } else {
                    Text("Supported: mainstream cloud models and any compatible endpoint.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(Text("Your own AI models"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editingConfig) { config in
            BYOEditorView(existing: config)
        }
        .sheet(isPresented: $isCreating) {
            BYOEditorView(existing: nil)
        }
    }
}

struct BYOEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = AIProviderStore.shared

    let existing: BYOProviderConfig?

    @State private var config: BYOProviderConfig
    @State private var apiKey: String = ""
    @State private var testState: TestState = .idle

    enum TestState: Equatable {
        case idle
        case testing
        case success
        case failure(String)
    }

    init(existing: BYOProviderConfig?) {
        self.existing = existing
        if let existing {
            _config = State(initialValue: existing)
            _apiKey = State(initialValue: AIProviderStore.shared.key(for: existing.id) ?? "")
        } else {
            _config = State(initialValue: BYOProviderConfig())
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(selection: $config.kind) {
                        ForEach(BYOProviderKind.allCases) { kind in
                            Text(kind.displayName).tag(kind)
                        }
                    } label: {
                        Text("Provider")
                    }
                    .onChange(of: config.kind) { _, newValue in
                        if config.baseURL.isEmpty || BYOProviderKind.allCases.contains(where: { $0.defaultBaseURL == config.baseURL }) {
                            config.baseURL = newValue.defaultBaseURL
                        }
                    }
                    TextField("Display name", text: $config.displayName)
                    TextField("Base URL", text: $config.baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    TextField(config.kind.modelPlaceholder, text: $config.model)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("API key", text: $apiKey)
                } header: {
                    Text("Model")
                } footer: {
                    Text("Model name is required. Any compatible gateway, local server, or proxy works by setting its base URL.")
                }

                Section {
                    Toggle("Supports vision", isOn: $config.supportsVision)
                    Toggle("Enabled", isOn: $config.enabled)
                        .tint(Theme.accentFill)
                    Button {
                        runTest()
                    } label: {
                        HStack(spacing: 8) {
                            if testState == .testing {
                                ProgressView().controlSize(.small)
                            }
                            Text("Test connection")
                        }
                    }
                    .disabled(!canTest)
                    switch testState {
                    case .success:
                        Text("Connection works.")
                            .font(Theme.captionFont)
                            .foregroundStyle(Theme.success)
                    case .failure(let message):
                        Text(message)
                            .font(Theme.captionFont)
                            .foregroundStyle(Theme.danger)
                    default:
                        EmptyView()
                    }
                } header: {
                    Text("Options")
                }
            }
            .navigationTitle(Text(existing == nil ? "Add model" : "Edit model"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!isValid)
                }
            }
        }
    }

    private var isValid: Bool {
        !config.trimmedModel.isEmpty && !config.trimmedBaseURL.isEmpty
    }

    private var canTest: Bool {
        isValid && !apiKey.isEmpty && testState != .testing
    }

    private func save() {
        store.upsert(config, key: apiKey.isEmpty ? nil : apiKey)
        dismiss()
    }

    private func runTest() {
        testState = .testing
        let configToTest = config
        let key = apiKey
        Task {
            let result = await BYOClient.testConnection(config: configToTest, apiKey: key)
            await MainActor.run {
                switch result {
                case .success:
                    testState = .success
                case .failure(let error):
                    let message = (error as? DirectorError)?.errorDescription ?? error.localizedDescription
                    testState = .failure(message)
                }
            }
        }
    }
}
