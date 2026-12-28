import SwiftUI

@main
struct HRVTrackerWatchApp: App {
    @StateObject private var model = WatchViewModel()

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environmentObject(model)
                .task {
                    model.loadCachedSnapshot()
                    await model.refresh(preservingNonEmptySnapshotOnEmptyResult: true)
                }
        }
    }
}
