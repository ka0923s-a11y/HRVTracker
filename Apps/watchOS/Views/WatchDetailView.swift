import SwiftUI
import HRVTrackerCore
import HRVTrackerUI

struct WatchDetailView: View {
    @EnvironmentObject private var model: WatchViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("詳細")
                    .font(.headline)

                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("データ信頼性")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Text(dataQualityText)
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundStyle(qualityColor)
                    }
                    ProgressView(value: (model.snapshot.analysis.dataQualityScore ?? 0) / 100)
                        .tint(qualityColor)
                    DetailLine(title: "記録カバー率", value: qualityPoints(model.snapshot.analysis.dataCoveragePoints, maximum: 45))
                    DetailLine(title: "測定頻度", value: qualityPoints(model.snapshot.analysis.dataFrequencyPoints, maximum: 25))
                    DetailLine(title: "新しさ", value: qualityPoints(model.snapshot.analysis.dataRecencyPoints, maximum: 30))
                }
                .compactCard(padding: 10, accent: qualityColor)

                BaselineMaturityCard(maturity: baselineMaturity, compact: true)
                    .compactCard(padding: 10, accent: HRVTheme.cyan)

                if model.snapshot.analysis.hasData {
                    VStack(alignment: .leading, spacing: 7) {
                        Label("測定条件", systemImage: "clock.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(HRVTheme.amber)
                        DetailLine(title: "午前比較", value: morningCoverageText)
                        DetailLine(title: "最新値", value: latestMeasurementMode)
                        Text("比較は午前4〜10時の記録を優先します。時間帯がそろうほど短期的な差を読み違えにくくなります。")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .compactCard(padding: 10, accent: HRVTheme.amber)
                }

                if !unavailableMetricNames.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("一部の指標は前回値", systemImage: "arrow.triangle.2.circlepath.circle.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(HRVTheme.amber)
                        Text(unavailableMetricNames.joined(separator: "・"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .compactCard(padding: 10, accent: HRVTheme.amber)
                }

                VStack(alignment: .leading, spacing: 7) {
                    Label("今日の目安", systemImage: "checklist")
                        .font(.caption.weight(.semibold))
                    Text(trainingHint)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(recoveryHabitHint)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .compactCard(padding: 10, accent: HRVTheme.mint)

                VStack(spacing: 7) {
                    DetailLine(title: "睡眠との関係", value: correlation(model.snapshot.analysis.sleepCorrelation))
                    DetailLine(title: "就寝ばらつき", value: bedtimeVariabilityText)
                    DetailLine(title: "睡眠時間ばらつき", value: sleepDurationVariabilityText)
                    DetailLine(title: "心拍との関係", value: correlation(model.snapshot.analysis.restingHeartRateCorrelation))
                    DetailLine(title: "睡眠記録", value: shortRecordText(latestSleepRecordEnd))
                    DetailLine(title: "心拍記録", value: shortRecordText(AnalyticsEngine.latestMetricPoint(model.snapshot.restingHeartRateSeries ?? [])?.date))
                    DetailLine(title: "呼吸記録", value: shortRecordText(model.snapshot.respiratoryRateRecordedAt))
                    DetailLine(title: "運動/7日", value: model.snapshot.workoutMinutes7.map { $0.formatted(.number.precision(.fractionLength(0))) + "分" } ?? "—")
                    DetailLine(title: "呼吸数", value: model.snapshot.respiratoryRate.map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "—")
                }
                .compactCard(padding: 10, accent: HRVTheme.cyan)

                if let reason = model.snapshot.analysis.dataQualityReasons?.first {
                    Label(reason, systemImage: "exclamationmark.circle")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("睡眠や心拍との関係は相関であり、因果関係ではありません。目覚めている時間は睡眠時間に含めず、日中の仮眠は除きます。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 4)
        }
    }

    private var unavailableMetricNames: [String] {
        (model.snapshot.unavailableMetrics ?? []).map(\.displayName)
    }

    private var baselineMaturity: BaselineMaturity {
        AnalyticsEngine.baselineMaturity(daily: model.snapshot.daily, endingAt: model.snapshot.generatedAt)
    }

    private var measurementConsistency: MeasurementConsistency {
        AnalyticsEngine.measurementConsistency(daily: model.snapshot.daily, withinDays: 14, endingAt: model.snapshot.generatedAt)
    }

    private var morningCoverageText: String {
        let coverage = measurementConsistency.morningCoverage.map { "・" + HRVFormatting.percent($0 * 100, signed: false) } ?? ""
        return "\(measurementConsistency.morningDayCount)/\(measurementConsistency.recordedDayCount)日" + coverage
    }

    private var latestMeasurementMode: String {
        guard let usesMorning = measurementConsistency.latestUsesMorningMeasurement else { return "—" }
        return usesMorning ? "午前優先" : "全日平均"
    }

    private var latestSleepRecordEnd: Date? {
        model.snapshot.sleepNights?
            .filter { $0.hours.isFinite && $0.hours > 0 && $0.end > $0.start }
            .map(\.end)
            .max()
    }

    private func shortRecordText(_ date: Date?) -> String {
        guard let date else { return "—" }
        return date.formatted(.dateTime.month().day().hour().minute())
    }

    private var trainingHint: String {
        guard model.snapshot.analysis.hasData else {
            return "HRV記録後に活動目安を表示します。まずは計測を優先してください。"
        }
        let base: String
        switch model.snapshot.analysis.recoveryBand {
        case .prime, .ready:
            base = "通常の活動が目安です。"
        case .balanced:
            base = "中強度までが目安です。"
        case .strained, .recover:
            base = "高強度は避けて回復を優先します。"
        }
        if let minutes = model.snapshot.workoutMinutes7, minutes < 30 {
            return base + "直近7日の運動は少なめなので短時間から調整します。"
        }
        if let minutes = model.snapshot.workoutMinutes7, minutes >= 300 {
            return base + "直近7日の運動は多めなので疲労感も確認します。"
        }
        return base
    }

    private var recoveryHabitHint: String {
        guard let minutes = model.snapshot.mindfulMinutes else {
            return "呼吸セッションを記録すると7日実績を反映できます。"
        }
        if minutes < 10 {
            return "マインドフルネスは7日で\(minutes.formatted(.number.precision(.fractionLength(0))))分。まず1〜3分から。"
        }
        return "マインドフルネスは7日で\(minutes.formatted(.number.precision(.fractionLength(0))))分。継続できています。"
    }

    private var bedtimeVariabilityText: String {
        guard let minutes = AnalyticsEngine.bedtimeVariabilityMinutes(sleepNights: model.snapshot.sleepNights ?? []) else { return "—" }
        return "±" + minutes.formatted(.number.precision(.fractionLength(0))) + "分"
    }

    private var sleepDurationVariabilityText: String {
        guard let hours = AnalyticsEngine.sleepDurationVariabilityHours(sleepNights: model.snapshot.sleepNights ?? []) else { return "—" }
        return "±" + hours.formatted(.number.precision(.fractionLength(1))) + "時間"
    }

    private var qualityColor: Color {
        let score = model.snapshot.analysis.dataQualityScore ?? 0
        if score >= 75 { return HRVTheme.mint }
        if score >= 55 { return HRVTheme.amber }
        return HRVTheme.rose
    }

    private var dataQualityText: String {
        guard let score = model.snapshot.analysis.dataQualityScore else { return "—" }
        let level = score >= 75 ? "高い" : score >= 55 ? "中" : "低い"
        return "\(level)・" + HRVFormatting.percent(score, signed: false)
    }


    private func qualityPoints(_ points: Double?, maximum: Double) -> String {
        guard let points else { return "—/\(Int(maximum))" }
        return "\(points.formatted(.number.precision(.fractionLength(0...1))))/\(Int(maximum))"
    }

    private func correlation(_ value: Double?) -> String {
        guard let value else { return "—" }
        let magnitude = abs(value)
        if magnitude < 0.2 { return "ほぼなし" }
        let strength = magnitude >= 0.7 ? "強い" : magnitude >= 0.4 ? "中程度" : "弱い"
        let direction = value > 0 ? "正" : "負"
        return "\(strength)\(direction)相関"
    }
}

private struct DetailLine: View {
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
