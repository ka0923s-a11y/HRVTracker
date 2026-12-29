import SwiftUI
import HRVTrackerUI

struct RootView: View {
    @EnvironmentObject private var model: AppViewModel
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    var body: some View {
        ZStack {
            HRVPremiumBackground().ignoresSafeArea()
            if hasCompletedOnboarding {
                MainTabView()
            } else {
                OnboardingView()
            }
            if scenePhase != .active {
                privacyOverlay
            }
        }
        .alert(model.errorTitle, isPresented: $model.showingError) {
            if model.authorizationState != .unavailable {
                Button("再試行") {
                    Task {
                        let connected = await model.requestAccessAndRefresh()
                        if connected {
                            hasCompletedOnboarding = true
                        }
                    }
                }
            }
            Button("閉じる", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "不明なエラーが発生しました")
        }
    }

    private var privacyOverlay: some View {
        ZStack {
            HRVPremiumBackground().ignoresSafeArea()
            VStack(spacing: 12) {
                PremiumIconBadge(systemImage: "lock.shield.fill", tint: HRVTheme.mint, size: 54)
                Text("HRVデータを保護しています")
                    .font(.headline)
                Text("アプリに戻ると表示を再開します")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
            .premiumCard(accent: HRVTheme.mint)
            .padding()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("HRVデータを保護しています")
    }
}

struct MainTabView: View {
    @AppStorage(HRVAppCommand.mainTabSelectionKey) private var selectedTab = 0
    @Environment(\.scenePhase) private var scenePhase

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
            selectedTab = HRVAppCommand.tabIndex(forURLHost: url.host)
        }
        .onAppear {
            applyPendingTabCommand()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            applyPendingTabCommand()
        }
    }

    private func applyPendingTabCommand() {
        let defaults = UserDefaults.standard
        guard let token = defaults.string(forKey: HRVAppCommand.pendingMainTabSelectionTokenKey),
              token != defaults.string(forKey: HRVAppCommand.handledMainTabSelectionTokenKey),
              defaults.object(forKey: HRVAppCommand.pendingMainTabSelectionKey) != nil else { return }
        let tab = defaults.integer(forKey: HRVAppCommand.pendingMainTabSelectionKey)
        guard (0...HRVAppCommand.settingsTab).contains(tab) else { return }
        selectedTab = tab
        defaults.set(token, forKey: HRVAppCommand.handledMainTabSelectionTokenKey)
    }
}
