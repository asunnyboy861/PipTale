import SwiftUI

struct RootView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationStack(path: $appState.path) {
            HomeView()
                .navigationDestination(for: AppState.Route.self) { route in
                    switch route {
                    case .director(let id):
                        DirectorView(projectID: id)
                    case .studio(let id):
                        StudioView(projectID: id)
                    case .settings:
                        SettingsView()
                    case .paywall:
                        PaywallView()
                    }
                }
        }
        .tint(Theme.accentFill)
        .task {
            #if DEBUG
            await SelfTestRunner.runIfRequested(appState: appState)
            #endif
        }
    }
}
