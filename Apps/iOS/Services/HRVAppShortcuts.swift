import AppIntents
import Foundation
import HRVTrackerCore

enum HRVAppCommand {
    static let mainTabSelectionKey = DeepLinkRouter.mainTabSelectionKey
    static let todayTab = DeepLinkRouter.todayTab
    static let analyticsTab = DeepLinkRouter.analyticsTab
    static let trendsTab = DeepLinkRouter.trendsTab
    static let insightsTab = DeepLinkRouter.insightsTab
    static let settingsTab = DeepLinkRouter.settingsTab

    static func tabIndex(forURLHost host: String?) -> Int {
        DeepLinkRouter.tabIndex(forURLHost: host)
    }

    static func requestTab(_ tab: Int) {
        DeepLinkRouter.requestTab(tab)
    }

    static func consumePendingTab() -> Int? {
        DeepLinkRouter.consumePendingTab()
    }
}

struct OpenRecoveryDashboardIntent: AppIntent {
    static let title: LocalizedStringResource = "回復ダッシュボードを開く"
    static let description = IntentDescription("HRVTrackerを開いて最新の回復スコアを確認します")
    static let openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        HRVAppCommand.requestTab(HRVAppCommand.todayTab)
        return .result()
    }
}


struct OpenDetailedAnalyticsIntent: AppIntent {
    static let title: LocalizedStringResource = "詳細解析を開く"
    static let description = IntentDescription("HRVTrackerを開いてベースライン、測定条件、データ信頼性を確認します")
    static let openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        HRVAppCommand.requestTab(HRVAppCommand.analyticsTab)
        return .result()
    }
}

struct OpenTrendsIntent: AppIntent {
    static let title: LocalizedStringResource = "HRVの推移を開く"
    static let description = IntentDescription("HRVTrackerを開いて選択した期間のトレンドと週別ヒートマップを確認します")
    static let openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        HRVAppCommand.requestTab(HRVAppCommand.trendsTab)
        return .result()
    }
}

struct OpenInsightsIntent: AppIntent {
    static let title: LocalizedStringResource = "HRVの洞察を開く"
    static let description = IntentDescription("HRVTrackerを開いて今日の行動ガイドと用語の説明を確認します")
    static let openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        HRVAppCommand.requestTab(HRVAppCommand.insightsTab)
        return .result()
    }
}


struct OpenSettingsIntent: AppIntent {
    static let title: LocalizedStringResource = "HRVTrackerの設定を開く"
    static let description = IntentDescription("HRVTrackerを開いてHealthKit、通知、表示、データ管理の設定を確認します")
    static let openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        HRVAppCommand.requestTab(HRVAppCommand.settingsTab)
        return .result()
    }
}

struct HRVAppShortcuts: AppShortcutsProvider {
    @AppShortcutsBuilder
    static var appShortcuts: [AppShortcut] {
            AppShortcut(
                intent: OpenRecoveryDashboardIntent(),
                phrases: [
                    "\(.applicationName)で回復スコアを見せて",
                    "\(.applicationName)で今日のHRVを見せて"
                ],
                shortTitle: "回復スコア",
                systemImageName: "waveform.path.ecg"
            )
            AppShortcut(
                intent: OpenDetailedAnalyticsIntent(),
                phrases: [
                    "\(.applicationName)で詳細解析を見せて",
                    "\(.applicationName)でHRVを詳しく見て"
                ],
                shortTitle: "詳細解析",
                systemImageName: "chart.bar.xaxis"
            )
            AppShortcut(
                intent: OpenTrendsIntent(),
                phrases: [
                    "\(.applicationName)でHRVの推移を見せて",
                    "\(.applicationName)でトレンドを見せて"
                ],
                shortTitle: "推移",
                systemImageName: "chart.xyaxis.line"
            )
            AppShortcut(
                intent: OpenInsightsIntent(),
                phrases: [
                    "\(.applicationName)で洞察を見せて",
                    "\(.applicationName)で今日の過ごし方を教えて"
                ],
                shortTitle: "洞察",
                systemImageName: "sparkles"
            )
            AppShortcut(
                intent: OpenSettingsIntent(),
                phrases: [
                    "\(.applicationName)で設定を開いて",
                    "\(.applicationName)で通知設定を開いて"
                ],
                shortTitle: "設定",
                systemImageName: "gearshape.fill"
            )
    }
}
