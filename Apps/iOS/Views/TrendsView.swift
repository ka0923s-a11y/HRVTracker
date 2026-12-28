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
                Label("HRVの流れ", systemImage: "chart.xyaxis.line")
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
        }
        .premiumCard()
    }

    private var weeklyAverageCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("週平均", systemImage: "calendar")
                .font(.headline)
            Chart(weeklyAverages) { week in
                BarMark(x: .value("週", week.label), y: .value("HRV", week.value))
                    .foregroundStyle(LinearGradient(colors: [HRVTheme.cyan, HRVTheme.mint], startPoint: .bottom, endPoint: .top))
                    .clipShape(RoundedRectangle(cornerRadius: 7))
            }
            .frame(height: 170)
            Text("週平均は睡眠・運動量の違いによる一日の変動を平滑化し、生活習慣の変化を確認しやすくします。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .premiumCard()
    }

    private var statisticsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("期間サマリー", systemImage: "list.number")
                .font(.headline)
            SummaryRow(title: "平均", value: HRVFormatting.milliseconds(Statistics.mean(filteredDaily.map(\.mean))))
            SummaryRow(title: "最高", value: HRVFormatting.milliseconds(filteredDaily.map(\.mean).max()))
            SummaryRow(title: "最低", value: HRVFormatting.milliseconds(filteredDaily.map(\.mean).min()))
            SummaryRow(title: "記録日数", value: "\(filteredDaily.count) 日")
            SummaryRow(title: "総サンプル数", value: "\(filteredDaily.reduce(0) { $0 + $1.sampleCount }) 件")
        }
        .premiumCard()
    }

    private var weeklyAverages: [WeekAverage] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: filteredDaily) { calendar.dateInterval(of: .weekOfYear, for: $0.date)?.start ?? $0.date }
        return grouped.keys.sorted().compactMap { start in
            guard let days = grouped[start], let mean = Statistics.mean(days.map(\.mean)) else { return nil }
            return WeekAverage(label: start.formatted(.dateTime.month(.abbreviated).day()), value: mean)
        }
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
