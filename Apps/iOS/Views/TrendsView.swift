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
                }
                .padding(.horizontal)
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
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("HRVは増えている？減っている？", systemImage: "chart.xyaxis.line")
                    .font(.headline)
                Spacer()
                Text(model.snapshot.analysis.trend.displayName)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(trendColor)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(trendColor.opacity(0.14), in: Capsule())
            }
            HRVTrendChart(daily: filteredDaily, baseline: model.snapshot.analysis.baseline28, height: 245)
            Text("午前4〜10時の記録を優先しているため、測定時間の差による見誤りを減らせます。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .premiumCard()
    }

    private var weeklyAverageCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("週平均", systemImage: "calendar")
                .font(.headline)
            if weeklyAverages.isEmpty {
                ContentUnavailableView(
                    "週平均なし",
                    systemImage: "calendar",
                    description: Text("HRVが記録されると週ごとの平均を表示します")
                )
                .frame(height: 170)
            } else {
                Chart(weeklyAverages) { week in
                    BarMark(x: .value("週", week.label), y: .value("HRV", week.value))
                        .foregroundStyle(LinearGradient(colors: [HRVTheme.cyan, HRVTheme.mint], startPoint: .bottom, endPoint: .top))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                .frame(height: 170)
                .accessibilityLabel("週平均HRVグラフ")
                .accessibilityValue(weeklyAccessibilityValue)
            }
            Text("週平均は睡眠・運動量の違いによる一日の変動を平滑化し、生活習慣の変化を確認しやすくします。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .premiumCard()
    }

    private var heatmapCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("10週ヒートマップ", systemImage: "square.grid.3x3.fill")
                .font(.headline)
            HRVHeatmap(daily: AnalyticsEngine.windowedDaily(model.snapshot.daily, withinDays: 70))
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
                Text("色なし＝記録なし")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
            Text("濃いほど午前帯優先のHRVが高い日です。色のない日は記録がありません。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .premiumCard()
    }

    private var statisticsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("期間サマリー", systemImage: "list.number")
                .font(.headline)
            SummaryRow(title: "平均", value: HRVFormatting.milliseconds(Statistics.mean(filteredDaily.map(\.preferredMean))))
            SummaryRow(title: "最高", value: HRVFormatting.milliseconds(filteredDaily.map(\.preferredMean).max()))
            SummaryRow(title: "最低", value: HRVFormatting.milliseconds(filteredDaily.map(\.preferredMean).min()))
            SummaryRow(title: "記録日数", value: "\(filteredDaily.count) 日")
            SummaryRow(title: "総サンプル数", value: "\(filteredDaily.reduce(0) { $0 + $1.sampleCount }) 件")
        }
        .premiumCard()
    }

    private var weeklyAverages: [WeekAverage] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: filteredDaily) { calendar.dateInterval(of: .weekOfYear, for: $0.date)?.start ?? $0.date }
        return grouped.keys.sorted().compactMap { start in
            guard let days = grouped[start], let mean = Statistics.mean(days.map(\.preferredMean)) else { return nil }
            return WeekAverage(label: start.formatted(.dateTime.month(.abbreviated).day()), value: mean)
        }
    }

    private var weeklyAccessibilityValue: String {
        guard let latest = weeklyAverages.last else { return "データなし" }
        return "\(weeklyAverages.count)週分、最新週\(latest.value.formatted(.number.precision(.fractionLength(0))))ミリ秒"
    }

    private var trendColor: Color {
        switch model.snapshot.analysis.trend {
        case .rising: return HRVTheme.mint
        case .stable: return HRVTheme.cyan
        case .insufficient: return HRVTheme.cyan
        case .falling: return HRVTheme.amber
        }
    }

    private struct WeekAverage: Identifiable {
        var id: String { label }
        let label: String
        let value: Double
    }
}

private struct HRVHeatmap: View {
    let daily: [DailyHRV]

    private struct Cell: Identifiable {
        let id: Int
        let date: Date
        let value: Double?
    }

    var body: some View {
        let columns = makeColumns()
        HStack(alignment: .top, spacing: 4) {
            ForEach(columns.indices, id: \.self) { columnIndex in
                VStack(spacing: 4) {
                    ForEach(columns[columnIndex]) { cell in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(color(for: cell.value))
                            .frame(width: 15, height: 15)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(accessibilityLabel(for: cell))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func makeColumns() -> [[Cell]] {
        let calendar = Calendar.current
        let end = calendar.startOfDay(for: Date())
        var values: [Date: Double] = [:]
        for day in daily {
            values[calendar.startOfDay(for: day.date)] = day.preferredMean
        }
        let cells = (0..<70).compactMap { offset -> Cell? in
            guard let date = calendar.date(byAdding: .day, value: offset - 69, to: end) else { return nil }
            return Cell(id: offset, date: date, value: values[date])
        }
        return stride(from: 0, to: cells.count, by: 7).map { start in
            Array(cells[start..<min(start + 7, cells.count)])
        }
    }

    private func color(for value: Double?) -> Color {
        guard let value else {
            return Color.primary.opacity(0.07)
        }
        guard let minimum = daily.map(\.preferredMean).min(), let maximum = daily.map(\.preferredMean).max(), maximum > minimum else {
            return HRVTheme.mint.opacity(0.68)
        }
        let normalized = (value - minimum) / (maximum - minimum)
        return HRVTheme.mint.opacity(0.24 + normalized * 0.76)
    }

    private func accessibilityLabel(for cell: Cell) -> String {
        let date = cell.date.formatted(date: .abbreviated, time: .omitted)
        if let value = cell.value {
            return "\(date)、HRV \(value.formatted(.number.precision(.fractionLength(0))))ミリ秒"
        }
        return "\(date)、記録なし"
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
