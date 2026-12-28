import SwiftUI
import HRVTrackerUI

struct WatchRootView: View {
    @EnvironmentObject private var model: WatchViewModel

    var body: some View {
        TabView {
            WatchDashboardView()
            WatchTrendsView()
            WatchDetailView()
            BreathSessionView()
        }
        .tabViewStyle(.verticalPage)
        .background(HRVTheme.appGradient.ignoresSafeArea())
        .alert("読み込みエラー", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}
