import SwiftUI
import HRVTrackerUI

struct RootView: View {
    @EnvironmentObject private var model: AppViewModel
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    var body: some View {
        ZStack {
            HRVTheme.appGradient.ignoresSafeArea()
            if hasCompletedOnboarding {
                MainTabView()
            } else {
                OnboardingView()
            }
        }
        .alert("データを読み込めません", isPresented: $model.showingError) {
            Button("再試行") {
                Task {
                    let connected = await model.requestAccessAndRefresh()
                    if connected {
                        hasCompletedOnboarding = true
                    }
                }
            }
            Button("閉じる", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "不明なエラーが発生しました")
        }
    }
}

struct MainTabView: View {
    @AppStorage(HRVAppCommand.mainTabSelectionKey) private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView()
                .tabItem { Label("今日", systemImage: "heart.text.square.fill") }
                .tag(0)
            AnalyticsView()
                .tabItem { Label("詳細", systemImage: "waveform.path.ecg") }
                .tag(1)
            TrendsView()
                .tabItem { Label("推移", systemImage: "chart.xyaxis.line") }
                .tag(2)
            InsightsView()
                .tabItem { Label("洞察", systemImage: "sparkles") }
                .tag(3)
            SettingsView()
                .tabItem { Label("設定", systemImage: "gearshape.fill") }
                .tag(4)
        }
        .tint(HRVTheme.mint)
        .onOpenURL { url in
            switch url.host {
            case "analytics": selectedTab = 1
            case "trends": selectedTab = 2
            case "insights": selectedTab = 3
            default: selectedTab = 0
            }
        }
    }
}
