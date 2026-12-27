import SwiftUI
import StoreKit

struct PaywallView: View {
    @EnvironmentObject private var purchase: PurchaseManager
    @Environment(\.dismiss) private var dismiss
    @State private var billing: Billing = .yearly

    enum Billing: String, CaseIterable, Identifiable {
        case monthly, yearly
        var id: String { rawValue }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                billingToggle
                proCard
                lifetimeCard
                teamCard
                freeCard
                legalSection
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(Text("PipTale Pro"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await purchase.loadProducts()
            await purchase.refresh()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Unlock your best reels.")
                .font(Theme.titleFont)
                .foregroundStyle(Theme.textPrimary)
            Text("No credits. Ever.")
                .font(Theme.headlineFont)
                .foregroundStyle(Theme.accentFill)
            Text("Cancel in 2 clicks. Local rendering stays unlimited.")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var billingToggle: some View {
        HStack(spacing: 6) {
            ForEach(Billing.allCases) { option in
                Button {
                    billing = option
                } label: {
                    HStack(spacing: 4) {
                        Text(option == .monthly ? "Monthly" : "Yearly")
                        if option == .yearly {
                            Text("Save 58%")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Theme.accentFill.opacity(billing == option ? 0.25 : 0.18), in: Capsule())
                        }
                    }
                    .font(Theme.captionFont.weight(.semibold))
                    .foregroundStyle(billing == option ? Theme.accentInk : Theme.textPrimary)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(billing == option ? Theme.accentFill : Theme.surface, in: Capsule())
                    .overlay(Capsule().stroke(Theme.border, lineWidth: billing == option ? 0 : 1))
                }
            }
        }
    }

    private func price(for id: PurchaseManager.ProductID, fallback: String) -> String {
        if let product = purchase.products.first(where: { $0.id == id.rawValue }) {
            return product.displayPrice
        }
        return fallback
    }

    private var yearlyMonthlyEquivalent: String {
        guard let product = purchase.products.first(where: { $0.id == PurchaseManager.ProductID.proYearly.rawValue }) else {
            return "$4.17"
        }
        let monthly = product.price / 12
        return monthly.formatted(product.priceFormatStyle)
    }

    private var proCard: some View {
        let monthlyPrice = price(for: .proMonthly, fallback: "$9.99")
        let yearlyPrice = price(for: .proYearly, fallback: "$49.99")
        let productID: PurchaseManager.ProductID = billing == .monthly ? .proMonthly : .proYearly
        let priceText = billing == .monthly ? "\(monthlyPrice) / month" : "\(yearlyPrice) / year"
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Pro")
                    .font(Theme.sectionFont)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("Most popular")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.accentInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Theme.accentFill, in: Capsule())
            }
            Text(priceText)
                .font(Theme.titleFont)
                .foregroundStyle(Theme.textPrimary)
            if billing == .yearly {
                Text("About \(yearlyMonthlyEquivalent) a month, billed once a year.")
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.textSecondary)
            }
            featureList([
                "Unlimited 1080p exports",
                "No watermark",
                "All caption styles and templates",
                "Batch variants: up to 12 from one recording",
                "Bring your own AI model (any provider or custom endpoint)",
                "Cloud Director with GLM (subscriptions only)"
            ])
            Button {
                Task { await purchase.purchase(productID) }
            } label: {
                HStack(spacing: 8) {
                    if purchase.isPurchasing { ProgressView().tint(Theme.accentInk) }
                    Text("Start 7-day free trial")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(purchase.isPurchasing)
            .accessibilityIdentifier("subscribeProButton")
            Text("7 days free, then \(priceText). Auto-renews until canceled. Manage or cancel anytime in Settings.")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.textSecondary)
        }
        .card(padding: 18)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.accentFill, lineWidth: 2)
        )
    }

    private var lifetimeCard: some View {
        let lifetimePrice = price(for: .studioLifetime, fallback: "$99.99")
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Studio Lifetime")
                    .font(Theme.sectionFont)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("Own it forever")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.amber)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Theme.amber.opacity(0.15), in: Capsule())
            }
            Text("\(lifetimePrice) once")
                .font(Theme.titleFont)
                .foregroundStyle(Theme.textPrimary)
            featureList([
                "Everything local, forever",
                "Unlimited 1080p exports and no watermark",
                "All caption styles and templates",
                "Batch variants: up to 12 from one recording",
                "Bring your own AI model, unlimited"
            ])
            Text("Hosted Cloud Director is not included — connect your own key.")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.textSecondary)
            Button {
                Task { await purchase.purchase(.studioLifetime) }
            } label: {
                Text("Buy once")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(purchase.isPurchasing)
            .accessibilityIdentifier("buyLifetimeButton")
        }
        .card(padding: 18)
    }

    private var teamCard: some View {
        let teamPrice = price(for: .teamMonthly, fallback: "$19.99")
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Team")
                    .font(Theme.headlineFont)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("\(teamPrice) / month")
                    .font(Theme.headlineFont)
                    .foregroundStyle(Theme.textPrimary)
            }
            Text("One bill for your app team. Includes every Pro feature and Cloud Director.")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.textSecondary)
            Button {
                Task { await purchase.purchase(.teamMonthly) }
            } label: {
                Text("Get Team")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(purchase.isPurchasing)
        }
        .card(padding: 16)
    }

    private var freeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Free")
                    .font(Theme.sectionFont)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("Free forever")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
            }
            Text("$0")
                .font(Theme.titleFont)
                .foregroundStyle(Theme.textPrimary)
            featureList([
                "Local rendering, unlimited projects",
                "Compact 720p exports with a small watermark",
                "3 exports a day",
                "2 caption styles and 2 templates",
                "Smart templates and on-device AI hooks (20 a day)"
            ])
            Button {
                dismiss()
            } label: {
                Text("Keep free")
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .card(padding: 18)
    }

    private func featureList(_ items: [LocalizedStringKey]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.accentFill)
                    Text(item)
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var legalSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let error = purchase.purchaseErrorMessage {
                Text(error)
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.danger)
            }
            Text("Subscriptions renew automatically unless canceled at least 24 hours before the end of the current period. Manage or cancel in your App Store account settings.")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.textSecondary)
            HStack(spacing: 16) {
                Link("Privacy Policy", destination: AppLinks.privacy)
                Link("Terms of Use", destination: AppLinks.terms)
                Button("Restore Purchases") {
                    Task { await purchase.restore() }
                }
                .accessibilityIdentifier("restorePurchasesButton")
            }
            .font(Theme.captionFont.weight(.semibold))
            .foregroundStyle(Theme.accentFill)
            Text("Prices in USD. Cancel anytime in 2 clicks.")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }
}
