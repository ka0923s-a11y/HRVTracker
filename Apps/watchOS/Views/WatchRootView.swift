import SwiftUI
import HRVTrackerUI

struct WatchRootView: View {
    @EnvironmentObject private var model: WatchViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TabView {
            WatchDashboardView()
            WatchTrendsView()
            WatchDetailView()
            BreathSessionView()
        }
        .tabViewStyle(.verticalPage)
        .background(HRVPremiumBackground().ignoresSafeArea())
        .onAppear { model.reduceMotionEnabled = reduceMotion }
        .onChange(of: reduceMotion) { _, newValue in model.reduceMotionEnabled = newValue }
        .alert(model.errorTitle, isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            if model.canRetryFailedOperation {
                Button("再試行") {
                    Task { await model.retryFailedOperation() }
                }
            }
            Button("閉じる", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}
