import WidgetKit
import SwiftUI
import HRVTrackerCore

struct RecoveryWidget: Widget {
    let kind = "HRVRecoveryWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HRVWidgetProvider()) { entry in
            RecoveryWidgetView(entry: entry)
                .containerBackground(Color(red: 0.04, green: 0.10, blue: 0.13), for: .widget)
        }
        .configurationDisplayName("回復スコア")
        .description("今日の回復状態をひと目で確認")
        .supportedFamilies([.systemSmall])
    }
}

struct BaselineWidget: Widget {
    let kind = "HRVBaselineWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HRVWidgetProvider()) { entry in
            BaselineWidgetView(entry: entry)
                .containerBackground(Color(red: 0.04, green: 0.10, blue: 0.13), for: .widget)
        }
        .configurationDisplayName("HRVベースライン")
        .description("最新HRV、28日差、14日スパークライン")
        .supportedFamilies([.systemMedium])
    }
}

struct DetailWidget: Widget {
    let kind = "HRVDetailWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HRVWidgetProvider()) { entry in
            DetailWidgetView(entry: entry)
                .containerBackground(Color(red: 0.04, green: 0.10, blue: 0.13), for: .widget)
        }
        .configurationDisplayName("HRV詳細")
        .description("回復スコア、HRV、睡眠、30日推移を表示")
        .supportedFamilies([.systemLarge, .systemExtraLarge])
    }
}

struct WellnessWidget: Widget {
    let kind = "HRVWellnessWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HRVWidgetProvider()) { entry in
            WellnessWidgetView(entry: entry)
                .containerBackground(Color(red: 0.04, green: 0.10, blue: 0.13), for: .widget)
        }
        .configurationDisplayName("コンディション")
        .description("睡眠、安静時心拍、運動時間、データ信頼性を表示")
        .supportedFamilies([.systemMedium])
    }
}

struct LockScreenHRVWidget: Widget {
    let kind = "HRVLockScreenWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HRVWidgetProvider()) { entry in
            LockScreenWidgetView(entry: entry)
                .containerBackground(Color.clear, for: .widget)
        }
        .configurationDisplayName("ロック画面HRV")
        .description("ロック画面で回復スコアとHRVを確認")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct HRVWidgetBundle: WidgetBundle {
    var body: some Widget {
        RecoveryWidget()
        BaselineWidget()
        DetailWidget()
        WellnessWidget()
        LockScreenHRVWidget()
    }
}
