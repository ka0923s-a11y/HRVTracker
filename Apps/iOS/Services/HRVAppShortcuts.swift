import AppIntents
import Foundation

enum HRVAppCommand {
    static let mainTabSelectionKey = "mainTabSelection"
    static let todayTab = 0
    static let analyticsTab = 1
    static let trendsTab = 2
    static let insightsTab = 3

    static func tabIndex(forURLHost host: String?) -> Int {
        switch host {
        case "analytics": return analyticsTab
        case "trends": return trendsTab
        case "insights": return insightsTab
        default: return todayTab
        }
    }
}

struct OpenRecoveryDashboardIntent: AppIntent {
    static var title: LocalizedStringResource = "回復ダッシュボードを開く"
    static var description = IntentDescription("HRVTrackerを開いて最新の回復スコアを確認します")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(HRVAppCommand.todayTab, forKey: HRVAppCommand.mainTabSelectionKey)
        return .result()
    }
}


struct OpenDetailedAnalyticsIntent: AppIntent {
    static var title: LocalizedStringResource = "詳細解析を開く"
    static var description = IntentDescription("HRVTrackerを開いてベースライン、測定条件、データ信頼性を確認します")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(HRVAppCommand.analyticsTab, forKey: HRVAppCommand.mainTabSelectionKey)
        return .result()
    }
}

struct OpenTrendsIntent: AppIntent {
    static var title: LocalizedStringResource = "HRVの推移を開く"
    static var description = IntentDescription("HRVTrackerを開いて14日トレンドと10週ヒートマップを確認します")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(HRVAppCommand.trendsTab, forKey: HRVAppCommand.mainTabSelectionKey)
        return .result()
    }
}

struct OpenInsightsIntent: AppIntent {
    static var title: LocalizedStringResource = "HRVの洞察を開く"
    static var description = IntentDescription("HRVTrackerを開いて今日の行動ガイドと用語の説明を確認します")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(HRVAppCommand.insightsTab, forKey: HRVAppCommand.mainTabSelectionKey)
        return .result()
    }
}

struct HRVAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        [
            AppShortcut(
                intent: OpenRecoveryDashboardIntent(),
                phrases: [
                    "\(.applicationName)で回復スコア",
                    "\(.applicationName)で今日のHRV"
                ],
                shortTitle: "回復スコア",
                systemImageName: "waveform.path.ecg"
            ),
            AppShortcut(
                intent: OpenDetailedAnalyticsIntent(),
                phrases: [
                    "\(.applicationName)で詳細解析",
                    "\(.applicationName)でHRVを詳しく見て"
                ],
                shortTitle: "詳細解析",
                systemImageName: "chart.bar.xaxis"
            ),
            AppShortcut(
                intent: OpenTrendsIntent(),
                phrases: [
                    "\(.applicationName)でHRVの推移",
                    "\(.applicationName)でトレンド"
                ],
                shortTitle: "推移",
                systemImageName: "chart.xyaxis.line"
            ),
            AppShortcut(
                intent: OpenInsightsIntent(),
                phrases: [
                    "\(.applicationName)で洞察",
                    "\(.applicationName)で今日の過ごし方"
                ],
                shortTitle: "洞察",
                systemImageName: "sparkles"
            )
        ]
    }
}
