import Foundation
import StoreKit
import Combine

@MainActor
final class PurchaseManager: ObservableObject {
    static let shared = PurchaseManager()

    enum ProductID: String, CaseIterable {
        case proMonthly = "com.zzoutuo.PipTale.pro.monthly"
        case proYearly = "com.zzoutuo.PipTale.pro.yearly"
        case studioLifetime = "com.zzoutuo.PipTale.studio.lifetime"
        case teamMonthly = "com.zzoutuo.PipTale.team.monthly"
    }

    @Published private(set) var plan: Plan = .free
    @Published private(set) var expiresAt: Date?
    @Published private(set) var products: [Product] = []
    @Published private(set) var isLoadingProducts = false
    @Published private(set) var isPurchasing = false
    @Published var purchaseErrorMessage: String?
    @Published private(set) var lastVerifiedAt: Date?

    private var updatesTask: Task<Void, Never>?

    var isPro: Bool { plan != .free }

    var canUseHostedGLM: Bool {
        plan == .proMonthly || plan == .proYearly || plan == .team
    }

    var canUseBYO: Bool { isPro }

    var planTitle: String {
        switch plan {
        case .free: return String(localized: "Free")
        case .proMonthly: return String(localized: "Pro Monthly")
        case .proYearly: return String(localized: "Pro Yearly")
        case .studioLifetime: return String(localized: "Studio Lifetime")
        case .team: return String(localized: "Team")
        }
    }

    private init() {
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                guard case .verified(let transaction) = result else { continue }
                await self?.apply(transaction: transaction)
                await transaction.finish()
            }
        }
        Task { await refresh() }
    }

    func loadProducts() async {
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            let fetched = try await Product.products(for: ProductID.allCases.map(\.rawValue))
            products = fetched.sorted { $0.price < $1.price }
        } catch {
            products = []
        }
    }

    func refresh() async {
        var best: Plan = .free
        var bestExpiry: Date?
        for id in ProductID.allCases {
            guard let result = await Transaction.currentEntitlement(for: id.rawValue) else { continue }
            guard case .verified(let transaction) = result else { continue }
            if transaction.revocationDate != nil { continue }
            if let expiry = transaction.expirationDate, expiry < Date() { continue }
            let candidate = Self.plan(for: transaction.productID)
            if Self.rank(candidate) > Self.rank(best) {
                best = candidate
                bestExpiry = transaction.expirationDate
            }
        }
        plan = best
        expiresAt = bestExpiry
        lastVerifiedAt = Date()
        objectWillChange.send()
    }

    func purchase(_ id: ProductID) async {
        purchaseErrorMessage = nil
        guard let product = products.first(where: { $0.id == id.rawValue }) else {
            await loadProducts()
            guard let reloaded = products.first(where: { $0.id == id.rawValue }) else {
                purchaseErrorMessage = String(localized: "This plan is not available right now. Please try again later.")
                return
            }
            await runPurchase(reloaded)
            return
        }
        await runPurchase(product)
    }

    private func runPurchase(_ product: Product) async {
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    purchaseErrorMessage = String(localized: "We could not verify this purchase. Please restore purchases.")
                    return
                }
                await apply(transaction: transaction)
                await transaction.finish()
            case .userCancelled:
                break
            case .pending:
                purchaseErrorMessage = String(localized: "Your purchase is pending approval.")
            @unknown default:
                break
            }
        } catch {
            purchaseErrorMessage = String(localized: "The purchase could not be completed. Please try again.")
        }
    }

    func restore() async {
        purchaseErrorMessage = nil
        do {
            try await AppStore.sync()
            await refresh()
        } catch {
            purchaseErrorMessage = String(localized: "Restore failed. Check your connection and try again.")
        }
    }

    private func apply(transaction: Transaction) async {
        let newPlan = Self.plan(for: transaction.productID)
        if Self.rank(newPlan) >= Self.rank(plan) {
            plan = newPlan
            expiresAt = transaction.expirationDate
            lastVerifiedAt = Date()
        }
        objectWillChange.send()
    }

    private static func plan(for productID: String) -> Plan {
        switch ProductID(rawValue: productID) {
        case .proMonthly: return .proMonthly
        case .proYearly: return .proYearly
        case .studioLifetime: return .studioLifetime
        case .teamMonthly: return .team
        case nil: return .free
        }
    }

    private static func rank(_ plan: Plan) -> Int {
        switch plan {
        case .free: return 0
        case .studioLifetime: return 1
        case .proMonthly: return 2
        case .proYearly: return 3
        case .team: return 4
        }
    }
}
