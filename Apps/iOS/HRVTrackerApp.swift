import SwiftUI
import HRVTrackerCore

@main
struct HRVTrackerApp: App {
    @StateObject private var model = AppViewModel()
    @AppStorage("appearancePreference") private var appearancePreference = "system"
    @Environment(\.scenePhase) private var scenePhase

    init() {
        BackgroundRefreshManager.register()
        NotificationManager.installDelegate()
    }

    private var preferredColorScheme: ColorScheme? {
        switch appearancePreference {
        case "light": return .light
        case "system": return nil
        default: return .dark
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .preferredColorScheme(preferredColorScheme)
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
