import SwiftUI

struct ContactSupportView: View {
    enum Subject: String, CaseIterable, Identifiable {
        case general
        case feature
        case bug
        case usage
        case performance
        case ui
        case other

        var id: String { rawValue }

        var title: String {
            switch self {
            case .general: return String(localized: "General")
            case .feature: return String(localized: "Feature Suggestion")
            case .bug: return String(localized: "Bug Report")
            case .usage: return String(localized: "Usage Question")
            case .performance: return String(localized: "Performance Issue")
            case .ui: return String(localized: "UI Improvement")
            case .other: return String(localized: "Other")
            }
        }

        var icon: String {
            switch self {
            case .general: return "bubble.left.fill"
            case .feature: return "lightbulb.fill"
            case .bug: return "ant.fill"
            case .usage: return "questionmark.circle.fill"
            case .performance: return "gauge.with.dots.needle.67percent"
            case .ui: return "paintpalette.fill"
            case .other: return "ellipsis.circle.fill"
            }
        }
    }

    @State private var selectedSubject: Subject = .general
    @State private var customSubject = ""
    @State private var name = ""
    @State private var email = ""
    @State private var message = ""
    @State private var isSubmitting = false
    @State private var statusMessage: String?
    @State private var statusIsError = false
    @State private var showSuccessAlert = false

    private let messageLimit = 1000

    private var emailIsValid: Bool {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = "^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$"
        return trimmed.range(of: pattern, options: .regularExpression) != nil
    }

    private var resolvedSubject: String {
        if selectedSubject == .other {
            let custom = customSubject.trimmingCharacters(in: .whitespacesAndNewlines)
            return custom.isEmpty ? Subject.other.title : custom
        }
        return selectedSubject.title
    }

    private var canSubmit: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        emailIsValid &&
        !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        (selectedSubject != .other || !customSubject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) &&
        !isSubmitting
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                subjectSection
                fieldLabel(Text("Name"))
                TextField("Your name", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .textContentType(.name)
                fieldLabel(Text("Email"))
                TextField("yourname@example.com", text: $email)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !email.isEmpty && !emailIsValid {
                    Text("Enter a valid email address.")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.danger)
                }
                fieldLabel(Text("Message"))
                ZStack(alignment: .topLeading) {
                    if message.isEmpty {
                        Text("Tell us what's on your mind...")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.textSecondary.opacity(0.7))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 14)
                    }
                    TextEditor(text: $message)
                        .font(Theme.bodyFont)
                        .frame(minHeight: 130)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .onChange(of: message) { _, newValue in
                            if newValue.count > messageLimit {
                                message = String(newValue.prefix(messageLimit))
                            }
                        }
                }
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.border, lineWidth: 1))
                Text("\(message.count) / \(messageLimit)")
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)

                Button {
                    submit()
                } label: {
                    HStack(spacing: 8) {
                        if isSubmitting {
                            ProgressView().tint(Theme.accentInk)
                        }
                        Text("Submit")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!canSubmit)
                .opacity(canSubmit ? 1 : 0.5)
                .accessibilityIdentifier("submitFeedbackButton")

                if let statusMessage {
                    Text(statusMessage)
                        .font(Theme.captionFont)
                        .foregroundStyle(statusIsError ? Theme.danger : Theme.success)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .multilineTextAlignment(.center)
                }

                Text("We only use your email to respond to this feedback.")
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(20)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(Text("Contact Support"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(Text("Thank you! Your feedback has been sent."), isPresented: $showSuccessAlert) {
            Button(role: .cancel) {} label: { Text("OK") }
        }
    }

    private func fieldLabel(_ text: Text) -> some View {
        text
            .font(Theme.headlineFont)
            .foregroundStyle(Theme.textPrimary)
    }

    private var subjectSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            fieldLabel(Text("Subject"))
            let gridItems = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
            LazyVGrid(columns: gridItems, spacing: 10) {
                ForEach(Subject.allCases.filter { $0 != .other }) { subject in
                    subjectTile(subject)
                }
            }
            subjectTile(.other)
            if selectedSubject == .other {
                TextField("Tell us the topic", text: $customSubject)
                    .textFieldStyle(.roundedBorder)
                    .padding(.top, 2)
            }
        }
    }

    private func subjectTile(_ subject: Subject) -> some View {
        let selected = selectedSubject == subject
        return Button {
            selectedSubject = subject
        } label: {
            VStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: subject.icon)
                        .font(.system(size: 20, weight: .semibold))
                        .frame(maxWidth: .infinity)
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 14, weight: .bold))
                            .offset(x: 6, y: -6)
                    }
                }
                Text(subject.title)
                    .font(Theme.captionFont.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(selected ? Theme.accentInk : Theme.textSecondary)
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .background(selected ? Theme.accentFill : Theme.surface2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(selected ? Color.clear : Theme.border, lineWidth: 1)
            )
            .scaleEffect(selected ? 1.02 : 1)
            .animation(.easeOut(duration: 0.15), value: selected)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(subject.title))
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func submit() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMessage = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canSubmit else { return }
        isSubmitting = true
        statusMessage = nil
        let payload: [String: String] = [
            "name": trimmedName,
            "email": trimmedEmail,
            "subject": resolvedSubject,
            "message": trimmedMessage,
            "app_name": "PipTale"
        ]
        var request = URLRequest(url: AppLinks.feedbackEndpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        Task {
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                let json = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
                await MainActor.run {
                    isSubmitting = false
                    if code == 200, (json["success"] as? Bool) == true {
                        statusIsError = false
                        statusMessage = nil
                        showSuccessAlert = true
                        name = ""
                        email = ""
                        message = ""
                        customSubject = ""
                        selectedSubject = .general
                    } else {
                        statusIsError = true
                        statusMessage = (json["error"] as? String) ?? String(localized: "Something went wrong. Please try again.")
                    }
                }
            } catch {
                await MainActor.run {
                    isSubmitting = false
                    statusIsError = true
                    statusMessage = String(localized: "Something went wrong. Please try again.")
                }
            }
        }
    }
}
