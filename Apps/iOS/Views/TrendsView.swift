import SwiftUI
import Charts
import HRVTrackerCore
import HRVTrackerUI

struct TrendsView: View {
    @EnvironmentObject private var model: AppViewModel
    @State private var selectedRange = 30

    private let ranges = [7, 30, 90, 180]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Picker("期間", selection: $selectedRange) {
                        ForEach(ranges, id: \.self) { days in
                            Text("\(days)日").tag(days)
                        }
                    }
                    .pickerStyle(.segmented)

                    trendCard
                    weeklyAverageCard
                    heatmapCard
                    statisticsCard
                    dailyDetailCard
                }
                .padding(.horizontal)
                .frame(maxWidth: HRVTheme.wideContentMaxWidth)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("長期推移")
        }
    }

    private var filteredDaily: [DailyHRV] {
        AnalyticsEngine.windowedDaily(model.snapshot.daily, withinDays: selectedRange)
    }

    private var trendCard: some View {
        let trend = rangeTrend
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("HRVは増えている？減っている？", systemImage: "chart.xyaxis.line")
                    .font(.headline)
                Spacer()
                PremiumStatusPill(trend.direction.displayName, systemImage: trendIcon(for: trend.direction), tint: trendColor(for: trend.direction))
            }
            HRVTrendChart(daily: filteredDaily, baseline: model.snapshot.analysis.baseline28, height: 245, expectedDayCount: selectedRange)
            Text("\(selectedRange)日範囲の傾き: \(rangeSlopeText(for: trend))。午前4〜10時の記録を優先しているため、測定時間の差による見誤りを減らせます。\(missingDayChartNote)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .premiumCard(accent: trendColor(for: trend.direction))
    }

    private var weeklyAverageCard: some View {
        let weeks = weeklyAverages
        return VStack(alignment: .leading, spacing: 14) {
            Label("週平均", systemImage: "calendar")
                .font(.headline)
            if weeks.isEmpty {
                ContentUnavailableView(
                    "週平均なし",
                    systemImage: "calendar",
                    description: Text("HRVが記録されると週ごとの平均を表示します")
                )
                .frame(height: 170)
            } else {
                Chart(weeks) { week in
                    BarMark(x: .value("週", week.label), y: .value("HRV", week.value))
                        .foregroundStyle(LinearGradient(colors: [HRVTheme.cyan, HRVTheme.mint], startPoint: .bottom, endPoint: .top))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                .frame(height: 170)
                .accessibilityLabel("週平均HRVグラフ")
                .accessibilityValue(weeklyAccessibilityValue(for: weeks))
            }
            weeklyComparisonSection
            weekdayWeekendSection
            Text("週平均は睡眠・運動量の違いによる一日の変動を平滑化し、生活習慣の変化を確認しやすくします。週次比較は直近7日とその前7日を比べた変化率で、体調や測定条件の差も考えて解釈してください。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .premiumCard(accent: HRVTheme.cyan)
    }


    private var weeklyComparisonSection: some View {
        let comparison = AnalyticsEngine.weeklyComparison(daily: model.snapshot.daily)
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 12) {
                WeekComparisonValue(title: "直近7日", value: comparison.currentMean)
                Image(systemName: comparison.hasEnoughData ? "arrow.right" : "minus")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                WeekComparisonValue(title: "前の7日", value: comparison.previousMean)
                Spacer()
                Text(comparison.hasEnoughData ? HRVFormatting.percent(comparison.deltaPercent) : "データ不足")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(weeklyComparisonColor(comparison))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(weeklyComparisonColor(comparison).opacity(0.14), in: Capsule())
            }
            if comparison.hasEnoughData {
                Text("直近7日は前の7日より\(HRVFormatting.percent(abs(comparison.deltaPercent ?? 0), signed: false))\(comparison.deltaPercent ?? 0 >= 0 ? "高め" : "低め")です。午前帯優先の平均を比較しています。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("週次比較には直近7日と前の7日の両方で4日以上の記録が必要です。現在は直近\(comparison.currentDayCount)日・前週\(comparison.previousDayCount)日です。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .compactCard(padding: 11, accent: weeklyComparisonColor(comparison))
        .accessibilityElement(children: .combine)
    }


    private var weekdayWeekendSection: some View {
        let comparison = AnalyticsEngine.weekdayWeekendComparison(daily: model.snapshot.daily)
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 12) {
                WeekComparisonValue(title: "平日", value: comparison.weekdayMean)
                Image(systemName: comparison.hasEnoughData ? "arrow.left.arrow.right" : "minus")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                WeekComparisonValue(title: "週末", value: comparison.weekendMean)
                Spacer()
                Text(comparison.hasEnoughData ? HRVFormatting.percent(comparison.deltaPercent) : "データ不足")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(HRVTheme.cyan)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(HRVTheme.cyan.opacity(0.14), in: Capsule())
            }
            if comparison.hasEnoughData {
                Text("直近28日で、週末は平日より\(HRVFormatting.percent(abs(comparison.deltaPercent ?? 0), signed: false))\(comparison.deltaPercent ?? 0 >= 0 ? "高め" : "低め")です。生活リズムの差を示すもので、高低だけで良し悪しは判断できません。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("平日/週末の比較には、直近28日の各3日以上の記録が必要です。現在は平日\(comparison.weekdayDayCount)日・週末\(comparison.weekendDayCount)日です。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .compactCard(padding: 11, accent: HRVTheme.cyan)
        .accessibilityElement(children: .combine)
    }

    private func weeklyComparisonColor(_ comparison: WeeklyHRVComparison) -> Color {
        guard comparison.hasEnoughData, let delta = comparison.deltaPercent else { return HRVTheme.cyan }
        if delta >= 3 { return HRVTheme.mint }
        if delta <= -3 { return HRVTheme.amber }
        return HRVTheme.cyan
    }

    private var heatmapCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("10週ヒートマップ", systemImage: "square.grid.3x3.fill")
                .font(.headline)
            HRVHeatmap(daily: heatmapDaily)
            DisclosureGroup("10週の日別記録を確認") {
                VStack(spacing: 0) {
                    ForEach(heatmapDayStatuses) { status in
                        HeatmapDayStatusRow(status: status)
                    }
                }
                .padding(.top, 8)
            }
            .font(.caption.weight(.medium))
            HStack(spacing: 8) {
                Text("低い")
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(HRVTheme.mint.opacity(0.24))
                    .frame(width: 18, height: 8)
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(HRVTheme.mint)
                    .frame(width: 18, height: 8)
                Text("高い")
                Spacer()
                Text("色なし＝過去の未記録")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
            Text("濃いほど午前帯優先のHRVが高い日です。色のない日は記録がなく、今日だけは薄い水色で記録待ちを示します。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .premiumCard(accent: HRVTheme.mint)
    }

    private var heatmapDaily: [DailyHRV] {
        AnalyticsEngine.windowedDaily(model.snapshot.daily, withinDays: 70)
    }

    private var heatmapDayStatuses: [HeatmapDayStatus] {
        let calendar = Calendar.current
        let end = calendar.startOfDay(for: Date())
        var days: [Date: DailyHRV] = [:]
        for day in heatmapDaily {
            days[calendar.startOfDay(for: day.date)] = day
        }
        return AnalyticsEngine.trailingDayStarts(count: 70, endingAt: end, calendar: calendar).enumerated().map { index, date in
            let day = days[date]
            return HeatmapDayStatus(
                id: index,
                date: date,
                value: day?.preferredMean,
                sampleCount: day?.sampleCount ?? 0,
                isPendingToday: date == end && day == nil
            )
        }
    }

    private var dailyDetailCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("日別の詳細", systemImage: "list.bullet.rectangle")
                .font(.headline)
            if recentDaily.isEmpty {
                ContentUnavailableView(
                    "日別データなし",
                    systemImage: "list.bullet.rectangle",
                    description: Text("HRVが記録されると日ごとの値と測定回数を表示します")
                )
                .frame(minHeight: 120)
            } else {
                ForEach(recentDaily) { day in
                    DailyRecordRow(day: day, baseline: model.snapshot.analysis.baseline28)
                }
                Text("午前4〜10時の記録がある日は「午前優先」、ない日は「全日平均」を表示します。28日差はその日の比較値がいつもの28日平均よりどれだけ高い/低いかです。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .premiumCard(accent: HRVTheme.violet)
    }

    private var recentDaily: [DailyHRV] {
        Array(filteredDaily.suffix(10).reversed())
    }

    private var missingDayStats: (count: Int, longestRun: Int, pendingToday: Bool) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var recordedDays: Set<Date> = []
        for day in filteredDaily {
            recordedDays.insert(calendar.startOfDay(for: day.date))
        }
        var missingCount = 0
        var currentRun = 0
        var longestRun = 0
        var pendingToday = false
        for date in AnalyticsEngine.trailingDayStarts(count: selectedRange, endingAt: today, calendar: calendar).reversed() {
            if recordedDays.contains(date) {
                currentRun = 0
            } else if date == today {
                pendingToday = true
            } else {
                missingCount += 1
                currentRun += 1
                longestRun = max(longestRun, currentRun)
            }
        }
        return (missingCount, longestRun, pendingToday)
    }

    private var missingDaySummaryText: String {
        let stats = missingDayStats
        if stats.count == 0 {
            return stats.pendingToday ? "今日は記録待ち" : "なし"
        }
        let pastText = "\(stats.count)日・最長連続\(stats.longestRun)日"
        return stats.pendingToday ? pastText + "・今日は記録待ち" : pastText
    }

    private var missingDayChartNote: String {
        let stats = missingDayStats
        guard stats.count > 0 || stats.pendingToday else { return "" }
        var sentences: [String] = []
        if stats.count > 0 {
            sentences.append("過去の未記録\(stats.count)日（最長連続\(stats.longestRun)日）は実測値がないため、線がつながっていても空白期間として読んでください。")
        }
        if stats.pendingToday {
            sentences.append("今日はまだ記録待ちのため未記録日数には含めていません。")
        }
        return sentences.joined(separator: "")
    }

    private var statisticsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("期間サマリー", systemImage: "list.number")
                .font(.headline)
            SummaryRow(title: "平均", value: HRVFormatting.milliseconds(Statistics.mean(filteredDaily.map(\.preferredMean))))
            SummaryRow(title: "記録日数", value: recordedDayCountText)
            SummaryRow(title: "記録カバー率", value: coverageText)
            SummaryRow(title: "未記録", value: missingDaySummaryText)
            SummaryRow(title: "最高の日", value: extremeDayText(isMaximum: true))
            SummaryRow(title: "最低の日", value: extremeDayText(isMaximum: false))
            SummaryRow(title: "総サンプル数", value: "\(filteredDaily.reduce(0) { $0 + $1.sampleCount }) 件")
        }
        .premiumCard(accent: HRVTheme.amber)
    }

    private var weeklyAverages: [WeekAverage] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: filteredDaily) { calendar.dateInterval(of: .weekOfYear, for: $0.date)?.start ?? $0.date }
        return grouped.keys.sorted().compactMap { start in
            guard let days = grouped[start], let mean = Statistics.mean(days.map(\.preferredMean)) else { return nil }
            return WeekAverage(label: start.formatted(.dateTime.month(.abbreviated).day()), value: mean)
        }
    }

    private func weeklyAccessibilityValue(for weeks: [WeekAverage]) -> String {
        guard let latest = weeks.last else { return "データなし" }
        return "\(weeks.count)週分、最新週\(latest.value.formatted(.number.precision(.fractionLength(0))))ミリ秒"
    }

    private var rangeTrend: TrendAssessment {
        AnalyticsEngine.assessTrend(daily: filteredDaily)
    }

    private func rangeSlopeText(for trend: TrendAssessment) -> String {
        guard let slope = trend.slopePerDay else { return "判定中" }
        return slope.formatted(.number.precision(.fractionLength(2))) + " ミリ秒/日"
    }

    private var completedDayCount: Int {
        max(1, selectedRange - (missingDayStats.pendingToday ? 1 : 0))
    }

    private var recordedDayCountText: String {
        let suffix = missingDayStats.pendingToday ? "（今日は記録待ち）" : ""
        return "\(filteredDaily.count)/\(completedDayCount) 日" + suffix
    }

    private var coverageText: String {
        HRVFormatting.percent(Double(filteredDaily.count) / Double(completedDayCount) * 100, signed: false)
    }

    private func extremeDayText(isMaximum: Bool) -> String {
        let extremeDay = isMaximum
            ? filteredDaily.max(by: { $0.preferredMean < $1.preferredMean })
            : filteredDaily.min(by: { $0.preferredMean < $1.preferredMean })
        guard let day = extremeDay else { return "—" }
        return day.date.formatted(.dateTime.month(.abbreviated).day()) + "・" + HRVFormatting.milliseconds(day.preferredMean)
    }

    private func trendColor(for direction: TrendDirection) -> Color {
        switch direction {
        case .rising: return HRVTheme.mint
        case .stable: return HRVTheme.cyan
        case .insufficient: return HRVTheme.cyan
        case .falling: return HRVTheme.amber
        }
    }

    private func trendIcon(for direction: TrendDirection) -> String {
        switch direction {
        case .rising: return "arrow.up.right"
        case .stable: return "arrow.right"
        case .insufficient: return "clock"
        case .falling: return "arrow.down.right"
        }
    }


    private struct WeekComparisonValue: View {
        let title: String
        let value: Double?

        var body: some View {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Text(HRVFormatting.milliseconds(value))
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private struct WeekAverage: Identifiable {
        var id: String { label }
        let label: String
        let value: Double
    }
}

private struct HRVHeatmap: View {
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric private var cellSize: CGFloat = 15
    @ScaledMetric private var missingSymbolSize: CGFloat = 6

    let daily: [DailyHRV]

    private struct Cell: Identifiable {
        let id: Int
        let date: Date
        let value: Double?
        let isPendingToday: Bool
    }

    var body: some View {
        let columns = makeColumns()
        HStack(alignment: .top, spacing: 4) {
            ForEach(columns.indices, id: \.self) { columnIndex in
                VStack(spacing: 4) {
                    ForEach(columns[columnIndex]) { cell in
                        RoundedRectangle(cornerRadius: scaledCellSize * 0.2, style: .continuous)
                            .fill(color(for: cell.value, isPendingToday: cell.isPendingToday))
                            .overlay {
                                if differentiateWithoutColor {
                                    RoundedRectangle(cornerRadius: scaledCellSize * 0.2, style: .continuous)
                                        .strokeBorder(Color.primary.opacity(cell.value == nil ? 0.32 : 0.12), lineWidth: cell.value == nil ? 1.2 : 0.7)
                                }
                            }
                            .overlay {
                                if differentiateWithoutColor && cell.value == nil {
                                    Image(systemName: cell.isPendingToday ? "clock" : "minus")
                                        .font(.system(size: scaledMissingSymbolSize, weight: .bold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(width: scaledCellSize, height: scaledCellSize)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("10週間のHRVヒートマップ")
        .accessibilityValue(heatmapAccessibilityValue)
    }

    private var scaledCellSize: CGFloat {
        min(cellSize, 22)
    }

    private var scaledMissingSymbolSize: CGFloat {
        min(missingSymbolSize, 9)
    }

    private var heatmapAccessibilityValue: String {
        let values = daily.map(\.preferredMean)
        guard !values.isEmpty, let mean = Statistics.mean(values), let latest = daily.last?.preferredMean else {
            return "記録なし"
        }
        var text = "\(values.count)日分、平均\(mean.formatted(.number.precision(.fractionLength(0))))ミリ秒、最新\(latest.formatted(.number.precision(.fractionLength(0))))ミリ秒"
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let hasToday = daily.contains { calendar.startOfDay(for: $0.date) == today }
        if !hasToday {
            text += "、今日は記録待ち"
        }
        return text
    }

    private func makeColumns() -> [[Cell]] {
        let calendar = Calendar.current
        let end = calendar.startOfDay(for: Date())
        var values: [Date: Double] = [:]
        for day in daily {
            values[calendar.startOfDay(for: day.date)] = day.preferredMean
        }
        let dates = Array(AnalyticsEngine.trailingDayStarts(count: 70, endingAt: end, calendar: calendar).reversed())
        let cells = dates.enumerated().map { index, date in
            Cell(id: index, date: date, value: values[date], isPendingToday: date == end && values[date] == nil)
        }
        return stride(from: 0, to: cells.count, by: 7).map { start in
            Array(cells[start..<min(start + 7, cells.count)])
        }
    }

    private func color(for value: Double?, isPendingToday: Bool) -> Color {
        guard let value else {
            return isPendingToday ? HRVTheme.cyan.opacity(0.2) : Color.primary.opacity(0.07)
        }
        guard let minimum = daily.map(\.preferredMean).min(), let maximum = daily.map(\.preferredMean).max(), maximum > minimum else {
            return HRVTheme.mint.opacity(0.68)
        }
        let normalized = (value - minimum) / (maximum - minimum)
        return HRVTheme.mint.opacity(0.24 + normalized * 0.76)
    }

}

private struct HeatmapDayStatus: Identifiable {
    let id: Int
    let date: Date
    let value: Double?
    let sampleCount: Int
    let isPendingToday: Bool
}

private struct HeatmapDayStatusRow: View {
    let status: HeatmapDayStatus

    var body: some View {
        HStack(spacing: 10) {
            Text(status.date.formatted(date: .abbreviated, time: .omitted))
                .font(.caption)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
            Spacer()
            if let value = status.value {
                Text("\(status.sampleCount)件")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(HRVFormatting.milliseconds(value))
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(HRVTheme.mint)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            } else {
                Text(status.isPendingToday ? "記録待ち" : "記録なし")
                    .font(.caption)
                    .foregroundStyle(status.isPendingToday ? HRVTheme.cyan : Color.secondary)
            }
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }
}

private struct DailyRecordRow: View {
    let day: DailyHRV
    let baseline: Double?

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(day.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.subheadline.weight(.semibold))
                Text("\(day.sampleCount)件・\(measurementBasis)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(HRVFormatting.milliseconds(day.preferredMean))
                    .font(.subheadline.monospacedDigit().weight(.bold))
                    .foregroundStyle(HRVTheme.mint)
                Text(rangeText)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                Text("28日差 \(baselineDeltaText)")
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(baselineDeltaColor)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private var measurementBasis: String {
        day.morningMean == nil ? "全日平均" : "午前優先"
    }


    private var baselineDeltaText: String {
        guard let baseline, baseline > 0 else { return "—" }
        return HRVFormatting.percent((day.preferredMean - baseline) / baseline * 100)
    }

    private var baselineDeltaColor: Color {
        guard let baseline, baseline > 0 else { return .secondary }
        let delta = (day.preferredMean - baseline) / baseline * 100
        if delta >= 5 { return HRVTheme.mint }
        if delta <= -5 { return HRVTheme.amber }
        return .secondary
    }

    private var rangeText: String {
        let minimum = day.minimum.formatted(.number.precision(.fractionLength(0)))
        let maximum = day.maximum.formatted(.number.precision(.fractionLength(0)))
        return day.minimum == day.maximum ? "範囲 \(minimum) ミリ秒" : "範囲 \(minimum)〜\(maximum) ミリ秒"
    }
}

private struct SummaryRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline.monospacedDigit().weight(.semibold))
        }
        .padding(.vertical, 3)
    }
}
