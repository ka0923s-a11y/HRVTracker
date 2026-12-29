import WidgetKit
import SwiftUI
import HRVTrackerCore
import HRVTrackerUI

struct ComplicationEntry: TimelineEntry {
    let date: Date
    let snapshot: HRVSnapshot
}

struct ComplicationProvider: TimelineProvider {
    func placeholder(in context: Context) -> ComplicationEntry {
        ComplicationEntry(date: Date(), snapshot: SampleData.snapshot)
    }

    func getSnapshot(in context: Context, completion: @escaping (ComplicationEntry) -> Void) {
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ComplicationEntry>) -> Void) {
        let current = entry()
        let shouldRefreshSoon = !current.snapshot.analysis.hasData || current.snapshot.latestMeasurementIsStale
        let refreshInterval: TimeInterval = shouldRefreshSoon ? 15 * 60 : 30 * 60
        let next = Date().addingTimeInterval(refreshInterval)
        completion(Timeline(entries: [current], policy: .after(next)))
    }

    private func entry() -> ComplicationEntry {
        ComplicationEntry(date: Date(), snapshot: SnapshotStore().loadDisplaySnapshot() ?? AnalyticsEngine.makeSnapshot(samples: []))
    }
}

private extension ComplicationEntry {
    var latestMeasurementIsStale: Bool {
        snapshot.latestMeasurementIsStale
    }
}

struct RecoveryComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ComplicationEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: entry.snapshot.analysis.hasData ? entry.snapshot.analysis.recoveryScore : 0, in: 0...100) {
                Image(systemName: entry.latestMeasurementIsStale ? "exclamationmark" : "heart.fill")
            } currentValueLabel: {
                Text(recoveryText)
                    .font(.system(.title3, design: .rounded, weight: .bold))
            }
            .gaugeStyle(.accessoryCircular)
            .accessibilityLabel("回復スコア")
            .accessibilityValue(entry.snapshot.analysis.hasData ? "\(recoveryText)点\(entry.latestMeasurementIsStale ? "、記録が古い可能性" : "")" : "記録なし")
        case .accessoryRectangular:
            HStack(spacing: 8) {
                PremiumIconBadge(systemImage: "waveform.path.ecg", tint: HRVTheme.mint, size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("回復 \(recoveryText)")
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text("HRV \(HRVFormatting.milliseconds(entry.snapshot.analysis.latestMilliseconds))")
                        .font(.caption)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    Text((entry.latestMeasurementIsStale ? "古い可能性・" : "") + "28日差 \(HRVFormatting.percent(entry.snapshot.analysis.deltaPercent))")
                        .font(.caption2)
                        .foregroundStyle(entry.latestMeasurementIsStale ? HRVTheme.amber : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryInline:
            Label("回復 \(recoveryText)", systemImage: entry.latestMeasurementIsStale ? "exclamationmark" : "heart.fill")
        case .accessoryCorner:
            Text(recoveryText)
                .font(.title3.weight(.bold))
                .widgetLabel("回復")
        default:
            Text(recoveryText)
        }
    }

    private var recoveryText: String {
        entry.snapshot.analysis.hasData ? HRVFormatting.score(entry.snapshot.analysis.recoveryScore) : "—"
    }
}

struct HRVValueComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ComplicationEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            VStack(spacing: 1) {
                Text(HRVFormatting.score(entry.snapshot.analysis.latestMilliseconds))
                    .font(.system(.title3, design: .rounded, weight: .bold))
                Text("ミリ秒")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("最新HRV")
            .accessibilityValue(hrvAccessibilityValue)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 3) {
                Text("HRV \(HRVFormatting.milliseconds(entry.snapshot.analysis.latestMilliseconds))")
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Text("ベースライン差 \(HRVFormatting.percent(entry.snapshot.analysis.deltaPercent))")
                    .font(.caption)
                    .foregroundStyle(deltaColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Text(entry.snapshot.analysis.hasData ? (entry.latestMeasurementIsStale ? "記録が古い可能性" : entry.snapshot.analysis.recoveryBand.displayName) : "未記録")
                    .font(.caption2)
                    .foregroundStyle(entry.latestMeasurementIsStale ? HRVTheme.amber : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryInline:
            if entry.latestMeasurementIsStale {
                Text("古い可能性・HRV \(hrvText)")
            } else {
                Text("HRV \(hrvText)")
            }
        case .accessoryCorner:
            Text(HRVFormatting.score(entry.snapshot.analysis.latestMilliseconds))
                .widgetLabel("HRV ミリ秒")
        default:
            Text(HRVFormatting.milliseconds(entry.snapshot.analysis.latestMilliseconds))
        }
    }

    private var deltaColor: Color {
        (entry.snapshot.analysis.deltaPercent ?? 0) >= 0 ? HRVTheme.mint : HRVTheme.amber
    }

    private var hrvText: String {
        entry.snapshot.analysis.latestMilliseconds.map { $0.formatted(.number.precision(.fractionLength(0))) + " ミリ秒" } ?? "—"
    }

    private var hrvAccessibilityValue: String {
        guard entry.snapshot.analysis.hasData else { return "記録なし" }
        var text = hrvText + "、ベースライン差" + HRVFormatting.percent(entry.snapshot.analysis.deltaPercent)
        if entry.latestMeasurementIsStale {
            text += "、記録が古い可能性"
        }
        return text
    }
}

struct TrendComplicationView: View {
    let entry: ComplicationEntry

    var body: some View {
        HStack(spacing: 8) {
            PremiumIconBadge(systemImage: trendIcon, tint: trendColor, size: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.snapshot.analysis.trend.displayName)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(sleepLineText)
                    .font(.caption)
                    .foregroundStyle(entry.snapshot.isMetricUnavailable(.sleepHours) ? HRVTheme.amber : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }


    private var sleepLineText: String {
        let value = entry.snapshot.sleepHours.map { $0.formatted(.number.precision(.fractionLength(1))) + "時間" } ?? "—"
        return "睡眠 \(value)" + (entry.snapshot.isMetricUnavailable(.sleepHours) ? "・前回値" : "")
    }

    private var trendIcon: String {
        switch entry.snapshot.analysis.trend {
        case .rising: return "arrow.up.right"
        case .stable: return "arrow.right"
        case .insufficient: return "clock"
        case .falling: return "arrow.down.right"
        }
    }

    private var trendColor: Color {
        switch entry.snapshot.analysis.trend {
        case .rising: return HRVTheme.mint
        case .stable: return HRVTheme.cyan
        case .insufficient: return HRVTheme.cyan
        case .falling: return HRVTheme.amber
        }
    }
}

struct RecoveryComplication: Widget {
    let kind = "HRVRecoveryComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ComplicationProvider()) { entry in
            RecoveryComplicationView(entry: entry)
        }
        .configurationDisplayName("回復スコア")
        .description("現在の回復スコアを表示します")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct HRVValueComplication: Widget {
    let kind = "HRVValueComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ComplicationProvider()) { entry in
            HRVValueComplicationView(entry: entry)
        }
        .configurationDisplayName("HRV値")
        .description("最新HRVとベースライン差を表示します")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct TrendComplication: Widget {
    let kind = "HRVTrendComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ComplicationProvider()) { entry in
            TrendComplicationView(entry: entry)
        }
        .configurationDisplayName("HRVトレンド")
        .description("14日トレンドと睡眠時間を表示します")
        .supportedFamilies([.accessoryRectangular])
    }
}

struct SleepComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ComplicationEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: min((entry.snapshot.sleepHours ?? 0) / 8, 1), in: 0...1) {
                Image(systemName: "bed.double.fill")
            } currentValueLabel: {
                Text(sleepShortText)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .gaugeStyle(.accessoryCircular)
            .accessibilityLabel("昨夜の睡眠")
            .accessibilityValue(entry.snapshot.sleepHours == nil ? "記録なし" : sleepText + (entry.snapshot.isMetricUnavailable(.sleepHours) ? "、前回値" : ""))
        case .accessoryInline:
            Text("睡眠 \(sleepText)")
        default:
            HStack(spacing: 8) {
                PremiumIconBadge(systemImage: "bed.double.fill", tint: HRVTheme.violet, size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("睡眠 \(sleepText)")
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("回復 \(recoveryText)" + (entry.snapshot.isMetricUnavailable(.sleepHours) ? "・睡眠前回値" : ""))
                        .font(.caption)
                        .foregroundStyle(entry.snapshot.isMetricUnavailable(.sleepHours) ? HRVTheme.amber : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var sleepText: String {
        entry.snapshot.sleepHours.map { $0.formatted(.number.precision(.fractionLength(1))) + "時間" } ?? "—"
    }

    private var sleepShortText: String {
        entry.snapshot.sleepHours.map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "—"
    }

    private var recoveryText: String {
        entry.snapshot.analysis.hasData ? HRVFormatting.score(entry.snapshot.analysis.recoveryScore) : "—"
    }
}

struct SleepComplication: Widget {
    let kind = "HRVSleepComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ComplicationProvider()) { entry in
            SleepComplicationView(entry: entry)
        }
        .configurationDisplayName("睡眠と回復")
        .description("昨夜の睡眠時間と回復スコアを表示します")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct HRVComplicationBundle: WidgetBundle {
    var body: some Widget {
        RecoveryComplication()
        HRVValueComplication()
        TrendComplication()
        SleepComplication()
    }
}
