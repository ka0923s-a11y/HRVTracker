import SwiftUI
import HRVTrackerCore
import HRVTrackerUI

struct WatchTrendsView: View {
    @EnvironmentObject private var model: WatchViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("14日トレンド")
                    .font(.headline)
                VStack(alignment: .leading, spacing: 9) {
                    HRVTrendChart(
                        daily: AnalyticsEngine.windowedDaily(model.snapshot.daily, withinDays: 14),
                        baseline: model.snapshot.analysis.baseline28,
                        height: 116,
                        showsLegend: false,
                        expectedDayCount: 14
                    )
                    Text("午前4〜10時の記録を優先して比較します。測定時間がそろうほど精度が上がります。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: 7) {
                        WatchMetricLine(title: "傾向", value: model.snapshot.analysis.trend.displayName)
                        WatchMetricLine(title: "7日", value: HRVFormatting.milliseconds(model.snapshot.analysis.baseline7))
                        WatchMetricLine(title: "28日", value: HRVFormatting.milliseconds(model.snapshot.analysis.baseline28))
                        WatchMetricLine(title: "変動", value: HRVFormatting.percent(model.snapshot.analysis.volatilityPercent, signed: false))
                    }
                }
                .compactCard(padding: 10, accent: HRVTheme.cyan)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("今週 vs 先週")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Text(weeklyComparison.hasEnoughData ? HRVFormatting.percent(weeklyComparison.deltaPercent) : "不足")
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundStyle(weeklyComparisonColor)
                    }
                    WatchMetricLine(title: "直近7日", value: HRVFormatting.milliseconds(weeklyComparison.currentMean))
                    WatchMetricLine(title: "前の7日", value: HRVFormatting.milliseconds(weeklyComparison.previousMean))
                    Text("直近7日は記録済みの当日を含む")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    if !weeklyComparison.hasEnoughData {
                        Text("両方の7日間で4日以上必要（直近\(weeklyComparison.currentDayCount)日・前週\(weeklyComparison.previousDayCount)日）")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .compactCard(padding: 10, accent: weeklyComparisonColor)
                if let insight = model.snapshot.insights.first {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(insight.title)
                            .font(.caption.weight(.semibold))
                        Text(insight.message)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .compactCard(padding: 10, accent: HRVTheme.severityColor(insight.severity))
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private var weeklyComparison: WeeklyHRVComparison {
        AnalyticsEngine.weeklyComparison(daily: model.snapshot.daily)
    }

    private var weeklyComparisonColor: Color {
        guard weeklyComparison.hasEnoughData, let delta = weeklyComparison.deltaPercent else { return HRVTheme.cyan }
        if delta >= 3 { return HRVTheme.mint }
        if delta <= -3 { return HRVTheme.amber }
        return HRVTheme.cyan
    }
}

private struct WatchMetricLine: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.monospacedDigit().weight(.semibold))
        }
    }
}
