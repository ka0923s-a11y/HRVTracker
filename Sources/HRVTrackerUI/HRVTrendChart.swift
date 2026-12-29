import SwiftUI
import Charts
import HRVTrackerCore

public struct HRVTrendChart: View {
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    public var daily: [DailyHRV]
    public var baseline: Double?
    public var height: CGFloat
    public var showsLegend: Bool
    public var expectedDayCount: Int?

    public init(daily: [DailyHRV], baseline: Double? = nil, height: CGFloat = 220, showsLegend: Bool = true, expectedDayCount: Int? = nil) {
        self.daily = daily
        self.baseline = baseline
        self.height = height
        self.showsLegend = showsLegend
        self.expectedDayCount = expectedDayCount
    }

    public var body: some View {
        if daily.isEmpty {
            ContentUnavailableView(
                "HRVデータなし",
                systemImage: "waveform.path.ecg",
                description: Text("Apple WatchでHRVが記録されるとグラフが表示されます")
            )
            .frame(height: height)
        } else {
            Chart {
                if let baseline {
                    RuleMark(y: .value("ベースライン", baseline))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                        .foregroundStyle(HRVTheme.cyan.opacity(0.8))
                        .annotation(position: .top, alignment: .trailing) {
                            if showsLegend {
                                Text("ベースライン")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(HRVTheme.cyan)
                            }
                        }
                }
                ForEach(daily) { day in
                    AreaMark(x: .value("日付", day.date), y: .value("HRV", day.preferredMean))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(LinearGradient(colors: [HRVTheme.mint.opacity(0.24), .clear], startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("日付", day.date), y: .value("HRV", day.preferredMean))
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                        .foregroundStyle(HRVTheme.mint)
                    PointMark(x: .value("日付", day.date), y: .value("HRV", day.preferredMean))
                        .symbol(isLatest(day) && differentiateWithoutColor ? .diamond : .circle)
                        .symbolSize(isLatest(day) ? 60 : 18)
                        .foregroundStyle(isLatest(day) ? HRVTheme.cyan : HRVTheme.mint.opacity(0.75))
                        .annotation(position: .top) {
                            if differentiateWithoutColor && isLatest(day) {
                                Text("最新")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(HRVTheme.cyan)
                            }
                        }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine().foregroundStyle(Color.primary.opacity(0.08))
                    AxisValueLabel {
                        if let number = value.as(Double.self) {
                            Text(number.formatted(.number.precision(.fractionLength(0))))
                                .font(.caption2)
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) { value in
                    AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day(), centered: true)
                }
            }
            .frame(height: height)
            .accessibilityLabel("HRV推移グラフ")
            .accessibilityValue(accessibilitySummary)
        }
    }

    private func isLatest(_ day: DailyHRV) -> Bool {
        day.id == daily.last?.id
    }

    private var accessibilitySummary: String {
        var parts = ["\(daily.count)日分"]
        if let latest = daily.last?.preferredMean {
            parts.append("最新\(latest.formatted(.number.precision(.fractionLength(0))))ミリ秒")
        }
        if let minimumDay = daily.min(by: { $0.preferredMean < $1.preferredMean }),
           let maximumDay = daily.max(by: { $0.preferredMean < $1.preferredMean }) {
            let dateText: (Date) -> String = { $0.formatted(.dateTime.month(.abbreviated).day()) }
            parts.append("最低\(minimumDay.preferredMean.formatted(.number.precision(.fractionLength(0))))ミリ秒は\(dateText(minimumDay.date))、最高\(maximumDay.preferredMean.formatted(.number.precision(.fractionLength(0))))ミリ秒は\(dateText(maximumDay.date))")
        }
        let calendar = Calendar.current
        let recordedDays = Set(daily.map { calendar.startOfDay(for: $0.date) })
        let missing: Int
        if let expectedDayCount {
            let today = calendar.startOfDay(for: Date())
            let expectedDays = Set(AnalyticsEngine.trailingDayStarts(count: expectedDayCount, endingAt: Date(), calendar: calendar).filter { $0 < today })
            missing = expectedDays.subtracting(recordedDays).count
        } else if let first = daily.first, let last = daily.last {
            let firstDay = calendar.startOfDay(for: first.date)
            let lastDay = calendar.startOfDay(for: last.date)
            if let span = calendar.dateComponents([.day], from: firstDay, to: lastDay).day {
                missing = max(0, span + 1 - recordedDays.count)
            } else {
                missing = 0
            }
        } else {
            missing = 0
        }
        if missing > 0 {
            parts.append("過去の欠測\(missing)日")
        }
        if !recordedDays.contains(calendar.startOfDay(for: Date())) {
            parts.append("今日は記録待ち")
        }
        if let baseline {
            parts.append("ベースライン\(baseline.formatted(.number.precision(.fractionLength(0))))ミリ秒")
        }
        return parts.joined(separator: "、")
    }
}

#Preview {
    HRVTrendChart(daily: SampleData.snapshot.daily, baseline: 58)
        .padding()
        .background(Color.black)
}
