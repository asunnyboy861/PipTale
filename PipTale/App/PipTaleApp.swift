import SwiftUI

@main
struct PipTaleApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var purchaseManager = PurchaseManager.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .environmentObject(purchaseManager)
                .tint(Theme.accent)
        }
    }
}
