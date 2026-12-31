import SwiftUI
import Foundation
import Charts
import HRVTrackerCore
import HRVTrackerUI

struct AnalyticsView: View {
    @EnvironmentObject private var model: AppViewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let measurementSourceInfo = measurementSourceSummaryInfo
        let latestMeasurementSamples = latestMeasurements
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if model.usesDemoData {
                        Label("デモデータを表示中。ウィジェットと通知は実データ専用で、共有CSV/レポートにはデモと明記されます。", systemImage: "eye.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(HRVTheme.amber)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(HRVTheme.amber.opacity(0.13), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    baselineSection
                    distributionSection
                    detailGrid
                    if analysis.hasData {
                        scoreBreakdownSection
                        measurementConsistencySection
                        if !measurementTimeDistribution.isEmpty {
                            measurementTimingSection
                        }
                        if !measurementSourceInfo.sources.isEmpty {
                            measurementSourceSection(sources: measurementSourceInfo.sources, duplicatedNames: measurementSourceInfo.duplicatedNames)
                        }
                        if !latestMeasurementSamples.isEmpty {
                            measurementTimelineSection(samples: latestMeasurementSamples, ambiguousSourceIdentifiers: measurementSourceInfo.ambiguousIdentifiers)
                        }
                    }
                    dataQualitySection
                    sleepHistorySection
                    correlationSection
                    exportSection
                    methodologySection
                }
                .padding(.horizontal)
                .frame(maxWidth: HRVTheme.wideContentMaxWidth)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("詳細解析")
        }
    }

    private var analysis: HRVAnalysis { model.snapshot.analysis }

    private var distributionDaily: [DailyHRV] {
        AnalyticsEngine.windowedDaily(model.snapshot.daily, withinDays: 30)
    }

    private var measurementConsistency: MeasurementConsistency {
        AnalyticsEngine.measurementConsistency(daily: model.snapshot.daily, withinDays: 14)
    }

    private var latestMeasurements: [HRVSample] {
        AnalyticsEngine.latestSamples(model.snapshot.samples ?? [], count: 8)
    }

    private var aggregationTimeZone: TimeZone {
        model.snapshot.aggregationTimeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? .current
    }

    private var measurementTimeDistribution: [MeasurementTimeBucket] {
        var calendar = Calendar.current
        calendar.timeZone = aggregationTimeZone
        return AnalyticsEngine.measurementTimeDistribution(samples: model.snapshot.samples ?? [], calendar: calendar)
    }

    private var measurementSourceSummaryInfo: (sources: [MeasurementSourceSummary], duplicatedNames: Set<String>, ambiguousIdentifiers: Set<String>) {
        let samples = model.snapshot.samples ?? []
        let sources = AnalyticsEngine.measurementSourceDistribution(samples: samples)
        var counts: [String: Int] = [:]
        for source in sources {
            counts[source.sourceName, default: 0] += 1
        }
        return (
            sources,
            Set(counts.filter { $0.value > 1 }.map(\.key)),
            AnalyticsEngine.ambiguousMeasurementSourceIdentifiers(samples: samples)
        )
    }

    private func measurementSourceNeedsDisambiguation(_ sample: HRVSample, ambiguousIdentifiers: Set<String>) -> Bool {
        guard let identifier = sample.sourceIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines), !identifier.isEmpty else { return false }
        return ambiguousIdentifiers.contains(identifier)
    }

    private var baselineMaturity: BaselineMaturity {
        AnalyticsEngine.baselineMaturity(daily: model.snapshot.daily, endingAt: model.snapshot.generatedAt)
    }

    private var baselineSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("いつもとの差", systemImage: "chart.bar.fill")
                .font(.headline)
                .foregroundStyle(HRVTheme.cyan)
            BaselineMaturityCard(maturity: baselineMaturity, compact: true)
                .padding(10)
                .background(HRVTheme.cyan.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            BaselineRow(title: "7日", value: analysis.baseline7, comparison: model.snapshot.daily.last?.preferredMean, tint: HRVTheme.cyan)
            BaselineRow(title: "28日", value: analysis.baseline28, comparison: model.snapshot.daily.last?.preferredMean, tint: HRVTheme.mint)
            BaselineRow(title: "90日", value: analysis.baseline90, comparison: model.snapshot.daily.last?.preferredMean, tint: HRVTheme.violet)
            Text("いつもの状態は直近の完了した日付から算出し、午前4〜10時の記録を優先します。測定条件をそろえることで、一時的な変動と継続的な変化を区別しやすくなります。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .premiumCard(accent: HRVTheme.cyan)
    }

    private var distributionSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("1日の中でのばらつき", systemImage: "chart.dots.scatter")
                .font(.headline)
                .foregroundStyle(HRVTheme.violet)
            if distributionDaily.isEmpty {
                ContentUnavailableView(
                    "ばらつきデータなし",
                    systemImage: "chart.dots.scatter",
                    description: Text("HRVが記録されると日内のばらつきを表示します")
                )
                .frame(minHeight: 190)
            } else {
                Chart(distributionDaily) { day in
                    BarMark(x: .value("日付", day.date), yStart: .value("最小", day.minimum), yEnd: .value("最大", day.maximum), width: 7)
                        .foregroundStyle(HRVTheme.cyan.opacity(0.30))
                        .clipShape(Capsule())
                    PointMark(x: .value("日付", day.date), y: .value("平均", day.mean))
                        .symbolSize(36)
                        .foregroundStyle(HRVTheme.mint)
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) {
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                    }
                }
                .frame(height: 190)
                .accessibilityLabel("30日の日別HRV分布グラフ")
                .accessibilityValue("最新値\(HRVFormatting.milliseconds(distributionDaily.last?.mean))")
            }
            Text("点はその日の全日平均、縦の帯は日内の最小〜最大です。トレンド画面の午前帯優先値とは役割が異なり、測定時間や体調によるばらつきを確認するための表示です。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .premiumCard(accent: HRVTheme.violet)
    }

    private var detailGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("統計の読み方")
                .font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 12)], spacing: 12) {
                MetricCard(title: "30日中央値", value: HRVFormatting.milliseconds(distributionMedian), detail: "全日平均の真ん中の値", systemImage: "chart.line.flattrend.xyaxis", tint: HRVTheme.cyan)
                MetricCard(title: "30日四分位範囲", value: quartileRange, detail: "普通の日の半分が入る広がり", systemImage: "chart.bar.xaxis", tint: HRVTheme.violet)
                MetricCard(title: "日ごとのばらつき", value: HRVFormatting.percent(analysis.volatilityPercent, signed: false), detail: "全記録の変動係数。低いほど安定", systemImage: "waveform.path", tint: HRVTheme.amber)
                MetricCard(title: "一貫性", value: HRVFormatting.percent(analysis.consistencyPercent, signed: false), detail: "全記録で日々の差が少ない度合い", systemImage: "checkmark.seal.fill", tint: HRVTheme.mint)
                MetricCard(title: "通常との差", value: analysis.zScore.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "—", detail: "28日の通常範囲との差。0に近いほど通常", systemImage: "ruler.fill", tint: HRVTheme.rose)
                MetricCard(title: "2週間の変化量", value: analysis.slopePerDay.map { $0.formatted(.number.precision(.fractionLength(2))) + " ミリ秒/日" } ?? "—", detail: "14日トレンドの傾き", systemImage: "arrow.up.forward", tint: HRVTheme.cyan)
            }
            Text("中央値と四分位範囲は直近30日の全日平均、Zスコアは28日ベースライン、傾きは14日ベースです。四分位範囲は健康な目標範囲ではなく、普通の日がどのくらい動くかを示します。14日の傾きだけで今後の体調を予測しないでください。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var scoreBreakdownSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("回復スコアの内訳", systemImage: "list.bullet.circle.fill")
                .font(.headline)
                .foregroundStyle(HRVTheme.mint)
            Text("52点の基準値に、次の要素を加減して0〜100に収めています。各要素は診断ではなく、スコアが動いた理由を把握するための目安です。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ScoreContributionRow(title: "ベースライン差", detail: "いつもの28日より高い/低い", points: analysis.baselineDeltaPoints, tint: HRVTheme.mint)
            ScoreContributionRow(title: "通常との差", detail: "Zスコアに基づく異常度", points: analysis.zScorePoints, tint: HRVTheme.cyan)
            ScoreContributionRow(title: "14日の傾き", detail: "継続的な上向き/下向き", points: analysis.trendSlopePoints, tint: HRVTheme.violet)
            ScoreContributionRow(title: "ばらつき", detail: "不安定さによる減点", points: analysis.volatilityPenaltyPoints, tint: HRVTheme.amber)
        }
        .premiumCard(accent: HRVTheme.mint)
    }


    private var measurementConsistencySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("測定条件のそろい方", systemImage: "clock.fill")
                .font(.headline)
                .foregroundStyle(HRVTheme.amber)
            MeasurementContextRow(
                title: "午前帯で比較できる日",
                value: "\(measurementConsistency.morningDayCount)/\(measurementConsistency.recordedDayCount)日" + coverageText,
                icon: "sunrise.fill",
                tint: HRVTheme.amber
            )
            MeasurementContextRow(
                title: "最新値の比較方法",
                value: latestMeasurementMode,
                icon: "waveform.path.ecg",
                tint: HRVTheme.mint
            )
            MeasurementContextRow(
                title: "記録密度",
                value: measurementDensityText,
                icon: "circle.grid.cross.fill",
                tint: HRVTheme.cyan
            )
            Label(measurementConditionNote, systemImage: measurementConditionIcon)
                .font(.caption)
                .foregroundStyle(measurementConditionColor)
                .fixedSize(horizontal: false, vertical: true)
        }
        .premiumCard(accent: HRVTheme.amber)
    }

    private var measurementTimingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("測定時間帯の傾向", systemImage: "clock.fill")
                .font(.headline)
                .foregroundStyle(HRVTheme.cyan)
            Text("取得期間内の個別測定を時間帯別に集計しています。午前帯は日ごとの比較で優先される時間帯です。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(measurementTimeDistribution) { bucket in
                MeasurementTimeBucketRow(bucket: bucket)
            }
            Text("HRVは睡眠や体内時計の影響で時間帯ごとに変わります。夜と午前の平均差だけで回復の良し悪しを判断しないでください。")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .premiumCard(accent: HRVTheme.cyan)
    }

    private func measurementSourceSection(sources: [MeasurementSourceSummary], duplicatedNames: Set<String>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("測定の提供元", systemImage: "applewatch")
                .font(.headline)
                .foregroundStyle(HRVTheme.mint)
            Text("HealthKitへ記録したアプリやデバイスごとの件数・割合・平均HRVです。提供元が変わると測定条件も変わることがあります。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(sources) { source in
                MeasurementSourceRow(source: source, showsIdentifier: duplicatedNames.contains(source.sourceName))
            }
            Text("平均差は測定条件や記録タイミングの違いを含みます。提供元ごとの数値だけで回復の良し悪しを判断しないでください。")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .premiumCard(accent: HRVTheme.mint)
    }

    private func measurementTimelineSection(samples: [HRVSample], ambiguousSourceIdentifiers: Set<String>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("最近の個別測定", systemImage: "list.bullet.rectangle")
                .font(.headline)
                .foregroundStyle(HRVTheme.violet)
            Text("新しい順に最大8件です。午前4〜10時の測定は日ごとの比較で優先され、それ以外の時刻は測定条件の違いとして解釈してください。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                ForEach(samples.indices, id: \.self) { index in
                    MeasurementSampleRow(
                        sample: samples[index],
                        timeZone: aggregationTimeZone,
                        showsIdentifier: measurementSourceNeedsDisambiguation(samples[index], ambiguousIdentifiers: ambiguousSourceIdentifiers)
                    )
                    if index < samples.count - 1 {
                        Divider()
                            .padding(.leading, 42)
                    }
                }
            }
            Text("すべての個別測定は測定CSVで確認できます。CSVには正確な記録時刻と提供元が含まれます。")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .premiumCard(accent: HRVTheme.violet)
    }

    private var coverageText: String {
        guard let coverage = measurementConsistency.morningCoverage else { return "" }
        return "・" + HRVFormatting.percent(coverage * 100, signed: false)
    }

    private var latestMeasurementMode: String {
        guard let usesMorning = measurementConsistency.latestUsesMorningMeasurement else { return "—" }
        return usesMorning ? "午前4〜10時優先" : "全日平均"
    }

    private var measurementDensityText: String {
        guard let average = measurementConsistency.averageSamplesPerRecordedDay else { return "—" }
        return average.formatted(.number.precision(.fractionLength(1))) + " 件/記録日"
    }

    private var measurementUsesMixedModes: Bool {
        measurementConsistency.mixedMeasurementModes || (measurementConsistency.morningCoverage ?? 1) < 0.5
    }

    private var measurementHasInsufficientData: Bool {
        measurementConsistency.recordedDayCount < 2
    }

    private var measurementConditionIcon: String {
        if measurementHasInsufficientData { return "info.circle.fill" }
        return measurementUsesMixedModes ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
    }

    private var measurementConditionColor: Color {
        if measurementHasInsufficientData { return .secondary }
        return measurementUsesMixedModes ? HRVTheme.amber : HRVTheme.mint
    }

    private var measurementConditionNote: String {
        if measurementConsistency.recordedDayCount == 0 {
            if model.snapshot.daily.isEmpty {
                return "直近14日の記録がないため、測定条件がそろっているかを判定できません。記録が増えると自動で判定します。"
            }
            return "直近14日の記録がないため、最近の測定条件がそろっているかは判定できません。最新値の比較方法は保存済みの記録から表示しています。"
        }
        if measurementConsistency.recordedDayCount == 1 {
            return "直近14日の記録が1日だけのため、日ごとの比較条件はまだ判定できません。数日分そろうまで短期的な差は参考程度にしてください。"
        }
        if measurementConsistency.mixedMeasurementModes {
            return "日によって午前帯優先と全日平均が混在しています。短期の上下は測定時間の差として現れている可能性があります。"
        }
        if (measurementConsistency.morningCoverage ?? 0) < 0.5 {
            return "午前帯の記録が少ないため、日によって比較条件が変わりやすい状態です。起床直後や睡眠中の記録が増えると精度が上がります。"
        }
        return "直近14日では比較条件が比較的そろっています。それでも体調・睡眠不足・運動負荷の影響は残ります。"
    }

    private var dataQualitySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("データ信頼性", systemImage: "checkmark.shield.fill")
                    .font(.headline)
                Spacer()
                Text(dataQualityText)
                    .font(.subheadline.monospacedDigit().weight(.bold))
                    .foregroundStyle(dataQualityColor)
            }
            ProgressView(value: (analysis.dataQualityScore ?? 0) / 100)
                .tint(dataQualityColor)
            VStack(spacing: 8) {
                DataQualityContributionRow(title: "記録カバー率", detail: "直近28日に記録がある日数", points: analysis.dataCoveragePoints, maximum: 45, tint: HRVTheme.cyan)
                DataQualityContributionRow(title: "測定頻度", detail: "記録日あたりのHRV測定回数", points: analysis.dataFrequencyPoints, maximum: 25, tint: HRVTheme.violet)
                DataQualityContributionRow(title: "新しさ", detail: "最新記録からの経過日数", points: analysis.dataRecencyPoints, maximum: 30, tint: HRVTheme.mint)
            }
            Text("信頼性は診断精度ではなく、比較に使える記録のそろい方です。最大100点の内訳は、記録カバー率45点・測定頻度25点・新しさ30点です。")
                .font(.caption2)
                .foregroundStyle(.secondary)
            if let reasons = analysis.dataQualityReasons, !reasons.isEmpty {
                ForEach(reasons, id: \.self) { reason in
                    Label(reason, systemImage: "exclamationmark.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                Label("十分な記録日数と測定頻度があります", systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(HRVTheme.mint)
            }
        }
        .premiumCard(accent: dataQualityColor)
    }

    private var dataQualityColor: Color {
        let score = analysis.dataQualityScore ?? 0
        if score >= 75 { return HRVTheme.mint }
        if score >= 55 { return HRVTheme.amber }
        return HRVTheme.rose
    }


    private var sleepHistorySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("睡眠履歴", systemImage: "bed.double.fill")
                    .font(.headline)
                    .foregroundStyle(HRVTheme.violet)
                Spacer()
                if model.snapshot.isMetricUnavailable(.sleepNights) {
                    Label("前回値", systemImage: "clock.arrow.circlepath")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(HRVTheme.amber)
                }
            }
            if recentSleepNights.isEmpty {
                ContentUnavailableView(
                    "睡眠履歴なし",
                    systemImage: "bed.double",
                    description: Text("Apple Watchで睡眠を記録すると、直近7夜の睡眠時間を表示します")
                )
                .frame(minHeight: 150)
            } else {
                Chart(recentSleepNights) { night in
                    BarMark(
                        x: .value("日", night.end.formatted(.dateTime.month(.abbreviated).day())),
                        y: .value("睡眠", night.hours)
                    )
                    .foregroundStyle(LinearGradient(colors: [HRVTheme.violet, HRVTheme.cyan], startPoint: .bottom, endPoint: .top))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .frame(height: 150)
                .accessibilityLabel("直近7夜の睡眠時間グラフ")
                .accessibilityValue(sleepHistoryAccessibilityValue)
                LazyVGrid(columns: sleepSummaryColumns, spacing: 10) {
                    SleepSummaryValue(title: "7夜平均", value: HRVFormatting.hours(averageRecentSleepHours))
                    SleepSummaryValue(title: "6時間未満", value: "\(recentSleepNights.filter { $0.hours < 6 }.count)夜")
                    SleepSummaryValue(title: "就寝ばらつき", value: bedtimeVariabilityText)
                    SleepSummaryValue(title: "睡眠時間ばらつき", value: sleepDurationVariabilityText)
                    if let latest = recentSleepNights.last {
                        SleepSummaryValue(title: "最新", value: HRVFormatting.hours(latest.hours))
                        SleepSummaryValue(title: "最新記録", value: latest.end.formatted(.dateTime.month(.abbreviated).day()))
                    }
                }
                if let latest = recentSleepNights.last {
                    HStack {
                        Label("就寝 \(latest.start.formatted(.dateTime.hour().minute()))", systemImage: "moon.fill")
                        Spacer()
                        Label("起床 \(latest.end.formatted(.dateTime.hour().minute()))", systemImage: "sunrise.fill")
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                }
            }
            Text("就寝ばらつきは90分未満、睡眠時間ばらつきは1.5時間未満なら比較的安定した目安です。これは健康目標ではなく、HRVとあわせて生活リズムを見る参考値です。")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("睡眠時間は夜またぎの睡眠区間だけを重複なく合計し、途中で目覚めていた時間は含めません。目覚めやベッドにいた記録でつながる中断は同じ夜として扱い、日中の仮眠は除きます。浅い睡眠・深い睡眠の内訳ではなく、HRV低下時の生活要因を探る補助です。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .premiumCard(accent: HRVTheme.violet)
    }

    private var sleepSummaryColumns: [GridItem] {
        if dynamicTypeSize >= .xLarge {
            return [GridItem(.flexible())]
        }
        return [GridItem(.flexible()), GridItem(.flexible())]
    }

    private var recentSleepNights: [SleepNight] {
        Array((model.snapshot.sleepNights ?? []).sorted { $0.end < $1.end }.suffix(7))
    }

    private var averageRecentSleepHours: Double? {
        Statistics.mean(recentSleepNights.map(\.hours))
    }

    private var bedtimeVariabilityText: String {
        guard let minutes = AnalyticsEngine.bedtimeVariabilityMinutes(sleepNights: model.snapshot.sleepNights ?? []) else { return "—" }
        return "±" + minutes.formatted(.number.precision(.fractionLength(0))) + "分"
    }

    private var sleepDurationVariabilityText: String {
        guard let hours = AnalyticsEngine.sleepDurationVariabilityHours(sleepNights: model.snapshot.sleepNights ?? []) else { return "—" }
        return "±" + hours.formatted(.number.precision(.fractionLength(1))) + "時間"
    }

    private var sleepHistoryAccessibilityValue: String {
        guard let average = averageRecentSleepHours else { return "記録なし" }
        var parts = ["直近\(recentSleepNights.count)夜の平均\(average.formatted(.number.precision(.fractionLength(1))))時間"]
        if let bedtime = AnalyticsEngine.bedtimeVariabilityMinutes(sleepNights: model.snapshot.sleepNights ?? []) {
            parts.append("就寝ばらつき\(bedtime.formatted(.number.precision(.fractionLength(0))))分")
        }
        if let duration = AnalyticsEngine.sleepDurationVariabilityHours(sleepNights: model.snapshot.sleepNights ?? []) {
            parts.append("睡眠時間ばらつき\(duration.formatted(.number.precision(.fractionLength(1))))時間")
        }
        return parts.joined(separator: "、")
    }

    private var correlationSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("関連指標", systemImage: "link")
                .font(.headline)
                .foregroundStyle(HRVTheme.cyan)
            CorrelationRow(title: "睡眠", value: HRVFormatting.hours(model.snapshot.sleepHours), note: "短睡眠はHRV低下と重なりやすい主要指標です", icon: "bed.double.fill", tint: HRVTheme.violet, metadata: metricRecordText(latestSleepRecordEnd))
            CorrelationRow(title: "安静時心拍", value: model.snapshot.restingHeartRate.map { $0.formatted(.number.precision(.fractionLength(0))) + " 拍/分" } ?? "—", note: "安静時心拍の上昇は回復不足や体調変化と重なることがあります", icon: "heart.fill", tint: HRVTheme.rose, metadata: metricRecordText(AnalyticsEngine.latestMetricPoint(model.snapshot.restingHeartRateSeries ?? [])?.date))
            CorrelationRow(title: "呼吸数", value: model.snapshot.respiratoryRate.map { $0.formatted(.number.precision(.fractionLength(1))) + " 回/分" } ?? "—", note: "睡眠中の呼吸数は体調変化の補助情報になります", icon: "lungs.fill", tint: HRVTheme.cyan, metadata: metricRecordText(model.snapshot.respiratoryRateRecordedAt))
            CorrelationRow(title: "マインドフルネス", value: model.snapshot.mindfulMinutes.map { $0.formatted(.number.precision(.fractionLength(0))) + " 分/7日" } ?? "—", note: "呼吸習慣は自律神経の回復行動として記録できます", icon: "leaf.fill", tint: HRVTheme.mint)
            CorrelationRow(title: "運動時間", value: model.snapshot.workoutMinutes7.map { $0.formatted(.number.precision(.fractionLength(0))) + " 分/7日" } ?? "—", note: "高負荷の運動後は一時的にHRVが下がることがあります", icon: "figure.run", tint: HRVTheme.cyan)
            CorrelationRow(title: "睡眠相関", value: correlationText(analysis.sleepCorrelation), note: "正に近いほど睡眠時間とHRVが同方向に動いています", icon: "bed.double.circle.fill", tint: HRVTheme.violet)
            CorrelationRow(title: "安静時心拍相関", value: correlationText(analysis.restingHeartRateCorrelation), note: "負に近いほど安静時心拍とHRVが逆方向に動いています", icon: "heart.circle.fill", tint: HRVTheme.rose)
            Text("相関は因果関係ではありません。睡眠不足がHRV低下の原因かどうかをこの係数だけでは断定できず、測定条件や第三者の要因も含みます。0.2未満はほぼなし、±0.7以上は強い目安です。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .premiumCard(accent: HRVTheme.cyan)
    }

    private var latestSleepRecordEnd: Date? {
        model.snapshot.sleepNights?
            .filter { $0.hours.isFinite && $0.hours > 0 && $0.end > $0.start }
            .map(\.end)
            .max()
    }

    private func metricRecordText(_ date: Date?) -> String? {
        guard let date else { return nil }
        return "最新記録 " + date.formatted(.dateTime.month().day().hour().minute())
    }

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            LazyVGrid(columns: exportColumns, spacing: 10) {
                ShareLink(item: ExportService.csvFile(snapshot: model.snapshot, isDemoData: model.usesDemoData), preview: SharePreview("HRV日別CSV")) {
                    ExportButtonLabel(title: "日別CSV", systemImage: "tablecells", tint: HRVTheme.mint)
                }
                .buttonStyle(.plain)
                .accessibilityHint("日単位に集計したHRVをCSVファイルで共有します")
                if hasMeasurementSamples {
                    ShareLink(item: ExportService.measurementCSVFile(snapshot: model.snapshot, isDemoData: model.usesDemoData), preview: SharePreview("HRV測定CSV")) {
                        ExportButtonLabel(title: "測定CSV", systemImage: "list.bullet.rectangle", tint: HRVTheme.violet)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("個別HRV測定の正確な記録時刻をCSVファイルで共有します")
                }
                ShareLink(item: ExportService.markdownReportFile(snapshot: model.snapshot, isDemoData: model.usesDemoData), preview: SharePreview("HRV詳細レポート")) {
                    ExportButtonLabel(title: "レポート", systemImage: "doc.richtext", tint: HRVTheme.cyan)
                }
                .buttonStyle(.plain)
                .accessibilityHint("解釈と注意を含む詳細レポートを共有します")
            }
            Text("測定CSVには個別HRVの正確な記録時刻・提供元・提供元識別子が含まれます。共有先での保管に注意してください。")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var exportColumns: [GridItem] {
        if dynamicTypeSize >= .xLarge {
            return [GridItem(.flexible(), spacing: 10)]
        }
        return [GridItem(.adaptive(minimum: 100), spacing: 10)]
    }

    private var hasMeasurementSamples: Bool {
        model.snapshot.samples?.isEmpty == false
    }

    private var methodologySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("解析方法", systemImage: "info.circle.fill")
                .font(.headline)
                .foregroundStyle(HRVTheme.violet)
            Text("Apple HealthKitのHRV（SDNN）を日単位で集計し、28日ベースライン差、Zスコア、14日の傾き、変動性から回復スコアを推定します。Apple Watchは主に睡眠中や安静時にHRVを記録するため、測定タイミングの違いが値へ影響することがあります。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            DisclosureGroup("計算式と対象期間") {
                VStack(alignment: .leading, spacing: 7) {
                    MethodologyRow(title: "回復スコア", detail: "52点 + ベースライン差×1.15 + Zスコア×7 + 14日傾き×4 − ばらつき減点。0〜100に制限します。")
                    MethodologyRow(title: "ベースライン", detail: "今日を含まない完了した日の午前帯優先HRVから、7/28/90日の平均を計算します。")
                    MethodologyRow(title: "データ不足時", detail: "不足している要素は加点も減点もしません。内訳では「不足」と表示し、信頼性スコアで記録不足を確認できます。")
                    MethodologyRow(title: "履歴の範囲", detail: "傾きは直近14日、分布表示は直近30日、変動性と一貫性は保存された履歴全体を使います。")
                    MethodologyRow(title: "タイムゾーン", detail: "日付と午前4〜10時の判定は現在のデバイスのタイムゾーンで行います。旅行後は過去データの時間帯分類が変わって見えることがあります。")
                }
                .padding(.top, 8)
            }
            .font(.caption.weight(.semibold))
            Text("このアプリは医療機器ではなく、疾病の診断・治療・予防を目的としません。")
                .font(.caption.weight(.semibold))
                .foregroundStyle(HRVTheme.amber)
            NavigationLink {
                GlossaryView()
            } label: {
                Label("用語集と安全な読み方を開く", systemImage: "book.closed.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(HRVTheme.mint.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .premiumCard(accent: HRVTheme.violet)
    }

    private var dataQualityText: String {
        guard let score = analysis.dataQualityScore else { return "—" }
        let level: String
        if score >= 75 {
            level = "高い"
        } else if score >= 55 {
            level = "中程度"
        } else {
            level = "低い"
        }
        return "\(level)・" + HRVFormatting.percent(score, signed: false)
    }

    private func correlationText(_ coefficient: Double?) -> String {
        guard let coefficient else { return "—" }
        let number = coefficient.formatted(.number.precision(.fractionLength(2)))
        let magnitude = abs(coefficient)
        if magnitude < 0.2 { return "ほぼなし " + number }
        let strength = magnitude >= 0.7 ? "強" : magnitude >= 0.4 ? "中" : "弱"
        let direction = coefficient > 0 ? "正" : "負"
        return "\(direction)相関・\(strength) " + number
    }

    private var distributionValues: [Double] {
        distributionDaily.map(\.mean)
    }

    private var distributionMedian: Double? {
        Statistics.median(distributionValues)
    }

    private var quartileRange: String {
        guard let p25 = Statistics.percentile(distributionValues, percentile: 0.25),
              let p75 = Statistics.percentile(distributionValues, percentile: 0.75) else { return "—" }
        return "\(p25.formatted(.number.precision(.fractionLength(0))))–\(p75.formatted(.number.precision(.fractionLength(0)))) ミリ秒"
    }
}


private struct MeasurementTimeBucketRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let bucket: MeasurementTimeBucket

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if dynamicTypeSize >= .xLarge {
                verticalTextLayout
            } else {
                horizontalTextLayout
            }
            ProgressView(value: bucket.ratio)
                .tint(tint)
        }
        .accessibilityElement(children: .combine)
    }

    private var horizontalTextLayout: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            titleGroup
            Spacer(minLength: 6)
            Text("\(bucket.sampleCount)件")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(tint)
            Text(HRVFormatting.percent(bucket.ratio * 100, signed: false))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            Text("平均 " + HRVFormatting.milliseconds(bucket.mean))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private var verticalTextLayout: some View {
        VStack(alignment: .leading, spacing: 4) {
            titleGroup
            Text("\(bucket.sampleCount)件・" + HRVFormatting.percent(bucket.ratio * 100, signed: false) + "・平均 " + HRVFormatting.milliseconds(bucket.mean))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var titleGroup: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(bucket.title)
                .font(.caption.weight(.bold))
            Text(bucket.rangeDescription)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var tint: Color {
        switch bucket.title {
        case "深夜": return HRVTheme.cyan
        case "午前帯": return HRVTheme.amber
        case "日中": return HRVTheme.mint
        default: return HRVTheme.violet
        }
    }
}

private struct MeasurementSourceRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let source: MeasurementSourceSummary
    let showsIdentifier: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if dynamicTypeSize >= .xLarge {
                verticalTextLayout
            } else {
                horizontalTextLayout
            }
            ProgressView(value: source.ratio)
                .tint(HRVTheme.mint)
        }
        .accessibilityElement(children: .combine)
    }

    private var horizontalTextLayout: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            titleGroup
            Spacer(minLength: 6)
            Text("\(source.sampleCount)件")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(HRVTheme.mint)
            Text(HRVFormatting.percent(source.ratio * 100, signed: false))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            Text("平均 " + HRVFormatting.milliseconds(source.mean))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private var verticalTextLayout: some View {
        VStack(alignment: .leading, spacing: 4) {
            titleGroup
            Text("\(source.sampleCount)件・" + HRVFormatting.percent(source.ratio * 100, signed: false) + "・平均 " + HRVFormatting.milliseconds(source.mean))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var identifierText: String {
        guard showsIdentifier, let sourceIdentifier = source.sourceIdentifier else { return "" }
        return "・ID " + sourceIdentifier
    }

    private var titleGroup: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(source.sourceName)
                .font(.caption.weight(.bold))
                .lineLimit(2)
                .minimumScaleFactor(0.75)
            Text("最新 " + HRVFormatting.compactDate(source.latestAt) + identifierText)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct MeasurementSampleRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let sample: HRVSample
    let timeZone: TimeZone
    let showsIdentifier: Bool

    var body: some View {
        if dynamicTypeSize >= .xLarge {
            verticalLayout
        } else {
            horizontalLayout
        }
    }

    private var horizontalLayout: some View {
        HStack(alignment: .center, spacing: 10) {
            icon
            VStack(alignment: .leading, spacing: 2) {
                Text(preciseMeasurementDateText)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(sourceText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 6)
            if isMorningMeasurement {
                morningBadge
            }
            Text(HRVFormatting.milliseconds(sample.milliseconds))
                .font(.subheadline.monospacedDigit().weight(.bold))
                .foregroundStyle(HRVTheme.violet)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    private var verticalLayout: some View {
        HStack(alignment: .top, spacing: 10) {
            icon
            VStack(alignment: .leading, spacing: 5) {
                Text(preciseMeasurementDateText)
                    .font(.caption.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(sourceText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    if isMorningMeasurement {
                        morningBadge
                    }
                    Text(HRVFormatting.milliseconds(sample.milliseconds))
                        .font(.subheadline.monospacedDigit().weight(.bold))
                        .foregroundStyle(HRVTheme.violet)
                }
            }
        }
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }

    private var icon: some View {
        Image(systemName: isMorningMeasurement ? "sunrise.fill" : "clock.fill")
            .font(.caption.weight(.semibold))
            .foregroundStyle(isMorningMeasurement ? HRVTheme.amber : HRVTheme.violet)
            .frame(width: 28, height: 28)
            .background((isMorningMeasurement ? HRVTheme.amber : HRVTheme.violet).opacity(0.13), in: Circle())
    }

    private var morningBadge: some View {
        Text("午前")
            .font(.caption2.weight(.bold))
            .foregroundStyle(HRVTheme.amber)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(HRVTheme.amber.opacity(0.13), in: Capsule())
    }

    private var isMorningMeasurement: Bool {
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        return (4...10).contains(calendar.component(.hour, from: sample.date))
    }

    private var preciseMeasurementDateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.timeZone = timeZone
        formatter.dateStyle = .medium
        formatter.timeStyle = .medium
        return formatter.string(from: sample.date)
    }

    private var sourceText: String {
        let trimmedName = sample.sourceName.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseName = trimmedName.isEmpty ? "不明な提供元" : trimmedName
        guard showsIdentifier, let sourceIdentifier = sample.sourceIdentifier else { return baseName }
        return baseName + "・ID " + sourceIdentifier
    }
}

private struct ExportButtonLabel: View {
    let title: String
    let systemImage: String
    let tint: Color

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(HRVTheme.onAccent)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(HRVTheme.accentGradient(for: tint), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .shadow(color: tint.opacity(0.20), radius: 10, x: 0, y: 5)
    }
}

private struct MethodologyRow: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption.weight(.semibold))
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ScoreContributionRow: View {
    let title: String
    let detail: String
    let points: Double?
    let tint: Color

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Circle()
                .fill(tint.opacity(0.85))
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(pointsText)
                .font(.subheadline.monospacedDigit().weight(.bold))
                .foregroundStyle(pointsColor)
                .frame(width: 66, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private var pointsText: String {
        guard let points else { return "不足" }
        let number = points.formatted(.number.precision(.fractionLength(1)))
        return points > 0 ? "+" + number + "点" : number + "点"
    }

    private var pointsColor: Color {
        guard let points else { return .secondary }
        if points > 0.5 { return HRVTheme.mint }
        if points < -0.5 { return HRVTheme.amber }
        return .secondary
    }
}




private struct SleepSummaryValue: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.monospacedDigit().weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct DataQualityContributionRow: View {
    let title: String
    let detail: String
    let points: Double?
    let maximum: Double
    let tint: Color

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.semibold))
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            ProgressView(value: min((points ?? 0) / maximum, 1))
                .tint(tint)
                .frame(width: 58)
            Text(pointsText)
                .font(.caption.monospacedDigit().weight(.semibold))
                .frame(width: 58, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private var pointsText: String {
        guard let points else { return "—/\(Int(maximum))点" }
        return "\(points.formatted(.number.precision(.fractionLength(0...1))))/\(Int(maximum))点"
    }
}

private struct MeasurementContextRow: View {
    let title: String
    let value: String
    let icon: String
    let tint: Color

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(tint.opacity(0.13), in: Circle())
            Text(title)
                .font(.subheadline)
            Spacer()
            Text(value)
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct BaselineRow: View {
    let title: String
    let value: Double?
    let comparison: Double?
    let tint: Color

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .frame(width: 44, alignment: .leading)
            ProgressView(value: normalizedValue, total: 1)
                .tint(tint)
            Text(HRVFormatting.milliseconds(value))
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .frame(width: 70, alignment: .trailing)
            Text(deltaText)
                .font(.caption.monospacedDigit())
                .foregroundStyle(deltaColor)
                .frame(width: 58, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private var normalizedValue: Double {
        guard let value else { return 0 }
        return min(max(value / 110, 0), 1)
    }

    private var deltaText: String {
        guard let value, let comparison, value > 0 else { return "—" }
        return HRVFormatting.percent((comparison - value) / value * 100)
    }

    private var deltaColor: Color {
        guard let value, let comparison else { return .secondary }
        return comparison >= value ? HRVTheme.mint : HRVTheme.amber
    }
}

private struct CorrelationRow: View {
    let title: String
    let value: String
    let note: String
    let icon: String
    let tint: Color
    var metadata: String? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(tint.opacity(0.13), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(title).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(value).font(.subheadline.monospacedDigit().weight(.semibold))
                }
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let metadata {
                    Label(metadata, systemImage: "clock")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
