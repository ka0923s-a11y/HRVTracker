import SwiftUI
import AppIntents
import HRVTrackerCore
import HRVTrackerUI

private extension HRVWidgetEntry {
    var latestMeasurementIsStale: Bool {
        snapshot.latestMeasurementIsStale
    }

    var unavailableMetricNames: [String] {
        (snapshot.unavailableMetrics ?? []).map(\.displayName)
    }
}

private struct WidgetDataStatusNote: View {
    let entry: HRVWidgetEntry

    var body: some View {
        if entry.latestMeasurementIsStale || !entry.unavailableMetricNames.isEmpty {
            Label(statusText, systemImage: "exclamationmark.circle.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(HRVTheme.amber)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .accessibilityElement(children: .combine)
        }
    }

    private var statusText: String {
        if entry.latestMeasurementIsStale && !entry.unavailableMetricNames.isEmpty {
            return "記録が古い可能性・一部前回値"
        }
        if entry.latestMeasurementIsStale {
            return "記録が古い可能性"
        }
        return "一部前回値"
    }
}

struct Sparkline: View {
    let values: [Double]
    let tint: Color
    var trend: TrendDirection? = nil
    var daily: [DailyHRV]? = nil

    init(values: [Double], tint: Color, trend: TrendDirection? = nil, daily: [DailyHRV]? = nil) {
        self.values = values
        self.tint = tint
        self.trend = trend
        self.daily = daily
    }

    init(daily windowedDaily: [DailyHRV], tint: Color, trend: TrendDirection? = nil) {
        self.init(values: windowedDaily.map(\.preferredMean), tint: tint, trend: trend, daily: windowedDaily)
    }

    var body: some View {
        GeometryReader { proxy in
            let normalized = normalizedValues
            Path { path in
                guard normalized.count > 1 else { return }
                let stepX = proxy.size.width / CGFloat(normalized.count - 1)
                for (index, value) in normalized.enumerated() {
                    let x = CGFloat(index) * stepX
                    let y = proxy.size.height * (1 - value)
                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }
            .stroke(
                LinearGradient(colors: [tint.opacity(0.50), tint], startPoint: .leading, endPoint: .trailing),
                style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
            )
            .shadow(color: tint.opacity(0.24), radius: 3, x: 0, y: 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("HRV推移グラフ")
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        guard let latest = values.last else { return "データなし" }
        var text = "最新値" + latest.formatted(.number.precision(.fractionLength(0))) + "ミリ秒"
        if let daily, daily.count == values.count,
           let minimumDay = daily.min(by: { $0.preferredMean < $1.preferredMean }),
           let maximumDay = daily.max(by: { $0.preferredMean < $1.preferredMean }) {
            let dateText: (Date) -> String = { $0.formatted(.dateTime.month(.abbreviated).day()) }
            text += "、最低" + minimumDay.preferredMean.formatted(.number.precision(.fractionLength(0))) + "ミリ秒は" + dateText(minimumDay.date) + "、最高" + maximumDay.preferredMean.formatted(.number.precision(.fractionLength(0))) + "ミリ秒は" + dateText(maximumDay.date)
        }
        if let trend {
            text += "、傾向は" + trend.displayName
        } else if let first = values.first, first > 0, values.count > 1 {
            let change = (latest - first) / first * 100
            if change >= 3 {
                text += "、期間内は上昇傾向"
            } else if change <= -3 {
                text += "、期間内は下降傾向"
            } else {
                text += "、期間内はほぼ安定"
            }
        }
        return text
    }

    private var normalizedValues: [CGFloat] {
        guard let minValue = values.min(), let maxValue = values.max(), maxValue > minValue else {
            return values.map { _ in 0.5 }
        }
        return values.map { CGFloat(($0 - minValue) / (maxValue - minValue)) }
    }
}

struct RecoveryWidgetView: View {
    let entry: HRVWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("回復", systemImage: "heart.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(HRVTheme.mint)
            Spacer(minLength: 0)
            HStack(alignment: .center) {
                if entry.snapshot.analysis.hasData {
                    ScoreRing(score: entry.snapshot.analysis.recoveryScore, title: "", size: 88)
                } else {
                    VStack(spacing: 2) {
                        Text("—").font(.system(.largeTitle, design: .rounded, weight: .bold))
                        Text("データ待ち").font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(width: 88, height: 88)
                }
                Spacer(minLength: 8)
            }
            Text(entry.snapshot.analysis.hasData ? (entry.latestMeasurementIsStale ? "記録が古い可能性" : entry.snapshot.analysis.recoveryBand.displayName) : "HRV記録待ち")
                .font(.caption.weight(.semibold))
                .foregroundStyle(entry.latestMeasurementIsStale ? HRVTheme.amber : (entry.snapshot.analysis.hasData ? HRVTheme.scoreColor(entry.snapshot.analysis.recoveryScore) : Color.secondary))
        }
        .widgetURL(URL(string: "hrvtracker://today"))
    }
}

struct BaselineWidgetView: View {
    let entry: HRVWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("HRVベースライン", systemImage: "waveform.path.ecg")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HRVTheme.mint)
                Spacer()
                Button(intent: RefreshHRVIntent()) {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.bold))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("HRVを更新")
                .foregroundStyle(HRVTheme.cyan)
            }
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(HRVFormatting.milliseconds(entry.snapshot.analysis.latestMilliseconds))
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Text("最新")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text(HRVFormatting.percent(entry.snapshot.analysis.deltaPercent))
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle((entry.snapshot.analysis.deltaPercent ?? 0) >= 0 ? HRVTheme.mint : HRVTheme.amber)
                    Text("28日差")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Sparkline(daily: AnalyticsEngine.windowedDaily(entry.snapshot.daily, withinDays: 14), tint: HRVTheme.cyan, trend: entry.snapshot.analysis.trend)
                .frame(height: 42)
            HStack {
                Label("傾向 \(entry.snapshot.analysis.trend.displayName)", systemImage: trendIcon(entry.snapshot.analysis.trend))
                Spacer()
                Text(baselineRecordCount < 28 ? "午前優先・暫定\(baselineRecordCount)/28" : "午前優先")
            }
            .font(.caption2.weight(.medium))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            WidgetDataStatusNote(entry: entry)
        }
        .widgetURL(URL(string: "hrvtracker://analytics"))
    }
}

private extension BaselineWidgetView {
    var baselineRecordCount: Int {
        AnalyticsEngine.baselineRecordCount(daily: entry.snapshot.daily, endingAt: entry.snapshot.generatedAt)
    }
}

struct DetailWidgetView: View {
    let entry: HRVWidgetEntry

    var body: some View {
        let trendDaily = AnalyticsEngine.windowedDaily(entry.snapshot.daily, withinDays: 30)
        let trendDirection = AnalyticsEngine.assessTrend(daily: trendDaily).direction
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("HRVTracker")
                        .font(.headline)
                    Text("更新 \(HRVFormatting.compactDate(entry.snapshot.generatedAt))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(intent: RefreshHRVIntent()) {
                    Label("更新", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(HRVTheme.mint)
            }
            HStack(spacing: 16) {
                if entry.snapshot.analysis.hasData {
                    ScoreRing(score: entry.snapshot.analysis.recoveryScore, title: "回復", size: 112)
                } else {
                    VStack(spacing: 2) {
                        Text("—").font(.system(.largeTitle, design: .rounded, weight: .bold))
                        Text("データ待ち").font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(width: 112, height: 112)
                }
                VStack(alignment: .leading, spacing: 8) {
                    WidgetMetric(title: "最新HRV", value: HRVFormatting.milliseconds(entry.snapshot.analysis.latestMilliseconds), tint: HRVTheme.mint)
                    WidgetMetric(title: "28日差", value: HRVFormatting.percent(entry.snapshot.analysis.deltaPercent), tint: HRVTheme.cyan)
                    WidgetMetric(title: "睡眠", value: HRVFormatting.hours(entry.snapshot.sleepHours), tint: HRVTheme.violet)
                }
            }
            Sparkline(daily: trendDaily, tint: HRVTheme.mint, trend: trendDirection)
                .frame(height: 56)
            WidgetDataStatusNote(entry: entry)
            if let insight = entry.snapshot.insights.first {
                Text(insight.title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
        }
        .widgetURL(URL(string: "hrvtracker://analytics"))
    }
}

struct WellnessWidgetView: View {
    let entry: HRVWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("コンディション", systemImage: "heart.text.square.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HRVTheme.violet)
                Spacer()
                Button(intent: RefreshHRVIntent()) {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.bold))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("HRVを更新")
                .foregroundStyle(HRVTheme.cyan)
            }
            HStack(spacing: 10) {
                WellnessMetric(icon: "bed.double.fill", title: "睡眠", value: HRVFormatting.hours(entry.snapshot.sleepHours), tint: HRVTheme.violet)
                WellnessMetric(icon: "heart.fill", title: "安静時心拍", value: entry.snapshot.restingHeartRate.map { $0.formatted(.number.precision(.fractionLength(0))) + " 拍/分" } ?? "—", tint: HRVTheme.rose)
            }
            HStack(spacing: 10) {
                WellnessMetric(icon: "figure.run", title: "運動/7日", value: entry.snapshot.workoutMinutes7.map { $0.formatted(.number.precision(.fractionLength(0))) + "分" } ?? "—", tint: HRVTheme.cyan)
                WellnessMetric(icon: "checkmark.shield.fill", title: "信頼性", value: HRVFormatting.percent(entry.snapshot.analysis.dataQualityScore, signed: false), tint: HRVTheme.mint)
            }
            Text("目安: \(widgetActionHint)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(HRVTheme.scoreColor(entry.snapshot.analysis.recoveryScore))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            WidgetDataStatusNote(entry: entry)
        }
        .widgetURL(URL(string: "hrvtracker://analytics"))
    }
}


private func trendIcon(_ trend: TrendDirection) -> String {
    switch trend {
    case .rising: return "arrow.up.right"
    case .stable: return "arrow.right"
    case .insufficient: return "clock"
    case .falling: return "arrow.down.right"
    }
}

private extension WellnessWidgetView {
    var widgetActionHint: String {
        guard entry.snapshot.analysis.hasData else { return "記録をつける" }
        guard !entry.latestMeasurementIsStale else { return "更新して確認" }
        switch entry.snapshot.analysis.recoveryBand {
        case .prime, .ready: return "通常の活動を検討"
        case .balanced: return "中強度までが目安"
        case .strained, .recover: return "回復を優先"
        }
    }
}

private struct WellnessMetric: View {
    let icon: String
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        HStack(spacing: 7) {
            PremiumIconBadge(systemImage: icon, tint: tint, size: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.caption.monospacedDigit().weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct LockScreenWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HRVWidgetEntry

    var body: some View {
        Group {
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
                VStack(alignment: .leading, spacing: 3) {
                    Text("回復 \(recoveryText)")
                        .font(.headline)
                    Text("HRV \(HRVFormatting.milliseconds(entry.snapshot.analysis.latestMilliseconds))")
                        .font(.caption)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text((entry.latestMeasurementIsStale ? "古い可能性・" : "") + "28日差 \(HRVFormatting.percent(entry.snapshot.analysis.deltaPercent))")
                        .font(.caption2)
                        .foregroundStyle(entry.latestMeasurementIsStale ? HRVTheme.amber : Color.secondary)
                }
            case .accessoryInline:
                if entry.latestMeasurementIsStale {
                    Text("古い可能性・HRV \(hrvText)・回復 \(recoveryText)")
                } else {
                    Text("回復 \(recoveryText)・HRV \(hrvText)")
                }
            default:
                Text(recoveryText)
            }
        }
        .widgetURL(URL(string: "hrvtracker://today"))
    }

    private var recoveryText: String {
        entry.snapshot.analysis.hasData ? HRVFormatting.score(entry.snapshot.analysis.recoveryScore) : "—"
    }

    private var hrvText: String {
        entry.snapshot.analysis.latestMilliseconds.map { $0.formatted(.number.precision(.fractionLength(0))) + " ミリ秒" } ?? "—"
    }
}

private struct WidgetMetric: View {
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.monospacedDigit().weight(.bold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}
