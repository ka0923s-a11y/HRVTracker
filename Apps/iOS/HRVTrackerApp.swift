import SwiftUI
import HRVTrackerCore

@main
struct HRVTrackerApp: App {
    @StateObject private var model = AppViewModel()
    @AppStorage("appearancePreference") private var appearancePreference = "dark"
    @Environment(\.scenePhase) private var scenePhase

    init() {
        BackgroundRefreshManager.register()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .preferredColorScheme(appearancePreference == "system" ? nil : ColorScheme.dark)
                .task {
                    model.loadCachedSnapshot()
                    await model.refreshIfStale()
                    BackgroundRefreshManager.schedule()
                }
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active else { return }
                    Task { await model.refreshIfStale() }
                }
        }
    }
}
