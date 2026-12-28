import AppIntents

struct OpenRecoveryDashboardIntent: AppIntent {
    static var title: LocalizedStringResource = "回復ダッシュボードを開く"
    static var description = IntentDescription("HRVTrackerを開いて最新の回復スコアを確認します")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        .result()
    }
}

struct HRVAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenRecoveryDashboardIntent(),
            phrases: [
                "\(.applicationName)で回復スコア",
                "\(.applicationName)で今日のHRV"
            ],
            shortTitle: "回復スコア",
            systemImageName: "waveform.path.ecg"
        )
    }
}
