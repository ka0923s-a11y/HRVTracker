import SwiftUI
import HRVTrackerCore

@main
struct HRVTrackerApp: App {
    @StateObject private var model = AppViewModel()
    @AppStorage("appearancePreference") private var appearancePreference = "dark"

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
                    BackgroundRefreshManager.schedule()
                }
        }
    }
}
