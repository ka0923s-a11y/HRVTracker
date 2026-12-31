import SwiftUI
import HRVTrackerCore
import HRVTrackerUI

struct DashboardView: View {
    @EnvironmentObject private var model: AppViewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let dashboardTrendDays = 30

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    heroSection
                    quickMetrics
                    if model.snapshot.analysis.hasData && !baselineMaturity.isComplete {
                        baselineJourneySection
                    }
                    if !unavailableMetricNames.isEmpty {
                        metricFallbackNotice
                    }
                    if model.snapshot.analysis.hasData {
                        if latestMeasurementIsStale {
                            staleGuidanceSection
                        } else {
                            actionPlanSection
                        }
                    }
                    trendSection
                    insightPreview
                    actionSection
                }
                .padding(.horizontal)
                .frame(maxWidth: HRVTheme.contentMaxWidth)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(Color.clear)
            .navigationTitle("今日のコンディション")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await model.refresh() }
                    } label: {
                        if model.isRefreshing {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                    .accessibilityLabel("最新データに更新")
                    .accessibilityValue(model.isRefreshing ? "更新中" : "待機中")
                }
            }
            .refreshable { await model.refresh() }
        }
    }

    private var heroSection: some View {
        VStack(spacing: 16) {
            if model.snapshot.analysis.hasData {
                ScoreRing(
                    score: model.snapshot.analysis.recoveryScore,
                    subtitle: model.snapshot.analysis.recoveryBand.displayName,
                    size: 198
                )
                if model.snapshot.healthExportImportedAt != nil && !model.usesDemoData {
                    PremiumStatusPill("書き出しXMLデータ", systemImage: "doc.fill", tint: HRVTheme.violet)
                    Text("ヘルスケア書き出し由来の実データです。最新化するにはXMLを再取り込みしてください")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                if model.usesDemoData {
                    PremiumStatusPill("デモデータを表示中", systemImage: "eye.fill", tint: HRVTheme.amber)
                    Text("デモは画面確認用です。ウィジェットと通知は実データ専用で、共有CSV/レポートには「デモ」と明記されます")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button {
                        Task { await model.disableDemoDataAndConnect() }
                    } label: {
                        Text(model.isRefreshing ? "接続中…" : "実データに接続")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(HRVTheme.onAccent)
                    }
                    .buttonStyle(PremiumPrimaryButtonStyle(tint: HRVTheme.mint))
                    .disabled(model.isRefreshing)
                }
                if hasLowDataQuality {
                    PremiumStatusPill("データ信頼性が低め", systemImage: "exclamationmark.shield.fill", tint: HRVTheme.amber)
                    Text(dataQualityReasonSummary)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                Text(model.snapshot.analysis.recoveryBand.guidance)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Text("回復スコアは0〜100の目安です。高いほど回復傾向ですが、体感を優先してください。")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        PremiumStatusPill("\(dashboardTrendDays)日・\(dashboardTrend.direction.displayName)", systemImage: trendIcon, tint: HRVTheme.cyan)
                        Label("更新 \(HRVFormatting.compactDate(model.snapshot.generatedAt))", systemImage: "clock")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if model.snapshot.analysis.latestDate != nil {
                        Label(latestMeasurementText, systemImage: latestMeasurementIsStale ? "exclamationmark.clock" : "waveform.path.ecg")
                            .font(.caption)
                            .foregroundStyle(latestMeasurementIsStale ? HRVTheme.amber : Color.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
            } else {
                if model.isRefreshing {
                    ProgressView()
                        .controlSize(.large)
                        .tint(HRVTheme.mint)
                    Text("HealthKitデータを確認しています")
                        .font(.title3.weight(.bold))
                    Text("Apple Watchの記録と利用許可を読み込んでいます。まだ結果がなくても、この画面のまま待てます。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                } else {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 48, weight: .semibold))
                        .foregroundStyle(HRVTheme.mint)
                    Text("HRVデータを待っています")
                        .font(.title3.weight(.bold))
                    Text("Apple WatchがHRVを記録すると、回復スコアとガイダンスを表示します。それまでは数値による判断を行いません。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                VStack(alignment: .leading, spacing: 9) {
                    SetupStepRow(number: 1, text: "HealthKitへの接続を許可する")
                    SetupStepRow(number: 2, text: "Apple Watchを装着して眠る")
                    SetupStepRow(number: 3, text: "今すぐ試す場合はWatchのマインドフルネスAppで呼吸セッションを行う")
                    SetupStepRow(number: 4, text: "記録後にこのアプリで結果を確認する")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
                VStack(alignment: .leading, spacing: 6) {
                    Label("表示されない主な理由", systemImage: "questionmark.circle")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(HRVTheme.cyan)
                    Text("・ヘルスケアの共有設定でHRVの読み取りが許可されていない")
                    Text("・Apple WatchがまだHRVを記録していない")
                    Text("許可状態はヘルスケアアプリの共有設定で確認できます。プライバシー保護のため、許可がない場合も「データなし」と同じ見え方になります。")
                        .foregroundStyle(.tertiary)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .compactCard(padding: 10, accent: HRVTheme.cyan)
                VStack(spacing: 8) {
                    Button {
                        Task { await model.requestAccessAndRefresh() }
                    } label: {
                        Text(model.isRefreshing ? "更新中…" : "HealthKitに接続して更新")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(HRVTheme.onAccent)
                    }
                    .buttonStyle(PremiumPrimaryButtonStyle(tint: HRVTheme.mint))
                    .disabled(model.isRefreshing)
                    if model.authorizationState == .entitlementMissing {
                        Text("現在の署名では直接HealthKitを利用できません。設定の書き出しデータ取り込みからexport.xmlを使えます。")
                            .font(.caption)
                            .foregroundStyle(HRVTheme.violet)
                            .multilineTextAlignment(.center)
                        Button("設定で書き出しXMLを使う") {
                            HRVAppCommand.requestTab(HRVAppCommand.settingsTab)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(HRVTheme.violet)
                    }
                    Button("デモで画面構成を確認") {
                        model.useDemoData()
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HRVTheme.cyan)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .premiumCard(padding: 20, accent: model.snapshot.analysis.hasData ? HRVTheme.scoreColor(model.snapshot.analysis.recoveryScore) : HRVTheme.mint)
    }

    private var quickMetrics: some View {
        VStack(alignment: .leading, spacing: 7) {
        LazyVGrid(columns: metricGridColumns, spacing: 12) {
            MetricCard(
                title: "最新HRV",
                value: HRVFormatting.milliseconds(model.snapshot.analysis.latestMilliseconds),
                detail: baselineDeltaSummary,
                systemImage: "waveform.path.ecg",
                tint: HRVTheme.mint
            )
            MetricCard(
                title: "睡眠",
                value: HRVFormatting.hours(model.snapshot.sleepHours),
                detail: sleepMetricDetail,
                systemImage: "bed.double.fill",
                tint: HRVTheme.violet
            )
            MetricCard(
                title: "安静時心拍",
                value: model.snapshot.restingHeartRate.map { $0.formatted(.number.precision(.fractionLength(0))) + " 拍/分" } ?? "—",
                detail: restingHeartRateMetricDetail,
                systemImage: "heart.fill",
                tint: HRVTheme.rose
            )
            MetricCard(
                title: "負荷の目安",
                value: model.snapshot.analysis.hasData ? HRVFormatting.score(model.snapshot.analysis.stressScore) : "—",
                detail: "回復スコアから推定。低いほど余裕あり",
                systemImage: "brain.head.profile",
                tint: HRVTheme.amber
            )
        }
        Text("負荷の目安は100−回復スコアで求めた逆指標です。心理的ストレスを直接測定するものではなく、回復余裕の少なさとして解釈してください。")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var metricGridColumns: [GridItem] {
        if dynamicTypeSize >= .xLarge {
            return [GridItem(.flexible(), spacing: 12)]
        }
        return [GridItem(.adaptive(minimum: 155), spacing: 12)]
    }

    private var baselineJourneySection: some View {
        BaselineMaturityCard(maturity: baselineMaturity)
            .premiumCard(accent: HRVTheme.cyan)
    }

    private var metricFallbackNotice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("一部の指標は前回値です", systemImage: "arrow.triangle.2.circlepath.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(HRVTheme.amber)
            Text("\(unavailableMetricNames.joined(separator: "・"))は直前の更新で取得できなかったため、利用可能な前回値を表示しています。次回更新に成功すると最新値へ戻ります。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .premiumCard(padding: 14, accent: HRVTheme.amber)
    }

    private var trendSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("HRVトレンド", systemImage: "chart.line.uptrend.xyaxis")
                    .font(.headline)
                Spacer()
                Text("直近\(dashboardTrendDaily.count)日")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HRVTrendChart(
                daily: dashboardTrendDaily,
                baseline: model.snapshot.analysis.baseline28,
                height: 210,
                expectedDayCount: dashboardTrendDays
            )
            Text("単位はミリ秒。線は午前帯を優先した日別値、点線は28日のいつもの水準です。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .premiumCard(accent: HRVTheme.cyan)
    }

    private var insightPreview: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("今日の重要ポイント", systemImage: "sparkles")
                .font(.headline)
            if let insight = model.snapshot.insights.first {
                InsightCard(insight: insight, compact: true)
            }
        }
    }

    private var actionSection: some View {
        VStack(spacing: 10) {
            ShareLink(item: ExportService.markdownReportFile(snapshot: model.snapshot, isDemoData: model.usesDemoData), preview: SharePreview("HRV詳細レポート")) {
                Label("詳細レポートを共有", systemImage: "square.and.arrow.up")
                    .font(.headline)
                    .foregroundStyle(HRVTheme.onAccent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(HRVTheme.accentGradient(for: HRVTheme.cyan), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                    }
                    .shadow(color: HRVTheme.cyan.opacity(0.22), radius: 12, x: 0, y: 6)
            }
            .buttonStyle(.plain)
            Text("数値は医療診断ではありません。体調に異常を感じた場合は医療専門家に相談してください。")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }



    private var staleGuidanceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("今日の提案は保留しています", systemImage: "clock.badge.exclamationmark.fill")
                .font(.headline)
                .foregroundStyle(HRVTheme.amber)
            Text("最新HRVが36時間より古いため、過去の回復スコアから今日の運動負荷を判断しません。Apple Watchを装着して記録し、更新してから確認してください。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                Task { await model.requestAccessAndRefresh() }
            } label: {
                Label("最新データを確認", systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(PremiumPrimaryButtonStyle(tint: HRVTheme.mint))
        }
        .premiumCard(accent: HRVTheme.amber)
    }

    private var actionPlanSection: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label("今日の過ごし方", systemImage: "checklist")
                .font(.headline)
            ActionGuidanceRow(icon: "figure.run", title: trainingGuidance.title, detail: trainingGuidance.detail, tint: HRVTheme.cyan)
            ActionGuidanceRow(icon: "bed.double.fill", title: sleepGuidance.title, detail: sleepGuidance.detail, tint: HRVTheme.violet)
            ActionGuidanceRow(icon: "brain.head.profile", title: stressGuidance.title, detail: stressGuidance.detail, tint: HRVTheme.mint)
            if hasLowDataQuality {
                VStack(alignment: .leading, spacing: 4) {
                    Label("データがまばらなため、今日の提案は目安として見てください", systemImage: "exclamationmark.circle.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(HRVTheme.amber)
                    Text(dataQualityReasonSummary)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Text("数値より体調と症状を優先してください。つらい症状がある場合は活動を控えます。")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .premiumCard(accent: HRVTheme.mint)
    }

    private var unavailableMetricNames: [String] {
        (model.snapshot.unavailableMetrics ?? []).map(\.displayName)
    }

    private var sleepMetricDetail: String {
        let freshness = metricRecordSuffix(latestSleepRecordEnd)
        if model.snapshot.isMetricUnavailable(.sleepHours) {
            return (model.snapshot.sleepHours == nil ? "直前の更新で取得失敗" : "取得失敗・前回値を表示") + freshness
        }
        guard let hours = model.snapshot.sleepHours else { return "昨夜の記録なし" + freshness }
        guard let baseline = AnalyticsEngine.previousSleepBaseline(sleepNights: model.snapshot.sleepNights ?? [], latestHours: hours) else {
            return "昨夜の推定睡眠時間" + freshness
        }
        let delta = hours - baseline
        let sign = delta >= 0 ? "+" : ""
        return "7夜平均比 " + sign + delta.formatted(.number.precision(.fractionLength(0...1))) + " 時間" + freshness
    }

    private var restingHeartRateMetricDetail: String {
        let series = model.snapshot.restingHeartRateSeries ?? []
        let latestPoint = AnalyticsEngine.latestMetricPoint(series)
        let freshness = metricRecordSuffix(latestPoint?.date)
        if model.snapshot.isMetricUnavailable(.restingHeartRate) {
            return (model.snapshot.restingHeartRate == nil ? "直前の更新で取得失敗" : "取得失敗・前回値を表示") + freshness
        }
        guard let restingHeartRate = model.snapshot.restingHeartRate else { return "直近14日の記録なし" + freshness }
        guard let latestMetricDate = latestPoint?.date,
              let baseline = AnalyticsEngine.dailyMeanMetricBaseline(from: series, endingAt: latestMetricDate) else {
            return "直近14日の最新値" + freshness
        }
        let delta = restingHeartRate - baseline
        let sign = delta >= 0 ? "+" : ""
        return "14日平均比 " + sign + delta.formatted(.number.precision(.fractionLength(0...1))) + " 拍/分" + freshness
    }

    private var latestSleepRecordEnd: Date? {
        model.snapshot.sleepNights?
            .filter { $0.hours.isFinite && $0.hours > 0 && $0.end > $0.start }
            .map(\.end)
            .max()
    }

    private var latestSleepIsFromCurrentWakeDay: Bool {
        guard let latestSleepRecordEnd else { return false }
        return Calendar.current.isDate(latestSleepRecordEnd, inSameDayAs: Date())
    }

    private func metricRecordSuffix(_ date: Date?) -> String {
        guard let date else { return "" }
        return "・最新 " + date.formatted(.dateTime.month().day().hour().minute())
    }

    private var baselineMaturity: BaselineMaturity {
        AnalyticsEngine.baselineMaturity(daily: model.snapshot.daily, endingAt: model.snapshot.generatedAt)
    }

    private var recoveryBand: RecoveryBand { model.snapshot.analysis.recoveryBand }

    private var dashboardTrendDaily: [DailyHRV] {
        AnalyticsEngine.windowedDaily(model.snapshot.daily, withinDays: dashboardTrendDays)
    }

    private var baselineDeltaSummary: String {
        guard let delta = model.snapshot.analysis.deltaPercent else { return "比較に必要な28日分が不足" }
        if delta >= 8 { return "いつもよりかなり高い" }
        if delta >= 3 { return "いつもより少し高い" }
        if delta > -3 { return "いつも通り" }
        if delta > -8 { return "いつもより少し低い" }
        return "いつもよりかなり低い"
    }

    private var trainingGuidance: (title: String, detail: String) {
        let base: (title: String, detail: String)
        switch recoveryBand {
        case .prime, .ready:
            base = ("通常〜高めの負荷も可能", "回復傾向が見られます。ただし体感が悪い日は無理をしないでください。")
        case .balanced:
            base = ("中強度までが目安", "きつさを感じたら強度を下げ、運動後の疲労感を確認しましょう。")
        case .strained, .recover:
            base = ("高強度は避ける", "散歩や軽いストレッチ中心にし、翌日の数値で回復を確認します。")
        }
        return (base.title, base.detail + workoutContext)
    }

    private var sleepGuidance: (title: String, detail: String) {
        if model.snapshot.isMetricUnavailable(.sleepHours) {
            return ("睡眠データは前回値", "直前の更新で取得できなかったため、昨夜の睡眠として断定せず記録の継続を優先してください。")
        }
        if let hours = model.snapshot.sleepHours {
            guard latestSleepIsFromCurrentWakeDay else {
                let latestText = latestSleepRecordEnd.map { HRVFormatting.compactDate($0) } ?? "不明"
                let updateAction = model.snapshot.healthExportImportedAt == nil ? "HealthKitデータを更新" : "新しいexport.xmlを再取り込み"
                return ("睡眠記録を更新", "最新の睡眠記録は\(latestText)です。古い睡眠時間を昨夜として扱わないため、\(updateAction)してから確認してください。")
            }
            if hours < 6 {
                return ("今夜は睡眠不足を回復", "昨夜の睡眠は短めです。予定を詰め込みすぎず、可能な範囲で早めに就寝しましょう。")
            }
            if hours < 7 {
                return ("少し早めの就寝がおすすめ", "昨夜の睡眠はやや短めです。15〜30分早い就寝で回復時間を確保しましょう。")
            }
        } else {
            return ("睡眠記録をつける", "睡眠記録があるとHRV低下の理由を分かりやすく解釈できます。Apple Watchを装着して眠りましょう。")
        }
        switch recoveryBand {
        case .prime, .ready:
            return ("睡眠リズムを維持", "起床時刻をそろえるとHRV比較が安定しやすくなります。")
        case .balanced:
            return ("15〜30分早い就寝を検討", "短睡眠が続くとHRV低下と重なりやすくなります。")
        case .strained, .recover:
            return ("今夜は睡眠を最優先", "十分な睡眠は回復の土台です。可能なら就寝時間を早めましょう。")
        }
    }

    private var stressGuidance: (title: String, detail: String) {
        let base: (title: String, detail: String)
        switch recoveryBand {
        case .prime, .ready:
            base = ("短い休息を維持", "1〜3分の呼吸や散歩を挟むと自律神経の負荷を下げやすくなります。")
        case .balanced, .strained, .recover:
            base = ("呼吸と水分を意識", "ゆっくりした呼吸、水分補給、短い休憩を優先してください。")
        }
        return (base.title, base.detail + mindfulnessContext)
    }

    private var workoutContext: String {
        if model.snapshot.isMetricUnavailable(.workoutMinutes) {
            return model.snapshot.workoutMinutes7 == nil ? "" : "直近7日の運動時間は前回値です。"
        }
        guard let minutes = model.snapshot.workoutMinutes7 else { return "" }
        if minutes < 30 {
            return "直近7日の運動は少なめです。回復が良い日も急に負荷を上げず、短時間から戻しましょう。"
        }
        if minutes >= 300 {
            return "直近7日の運動時間は多めです。数値が良くても疲労感があれば量を調整してください。"
        }
        return "直近7日の運動時間は\(minutes.formatted(.number.precision(.fractionLength(0))))分です。"
    }

    private var mindfulnessContext: String {
        if model.snapshot.isMetricUnavailable(.mindfulMinutes) {
            return model.snapshot.mindfulMinutes == nil ? "" : "マインドフルネス時間は前回値です。"
        }
        guard let minutes = model.snapshot.mindfulMinutes else {
            return "Apple Watchの呼吸セッションを記録すると、7日間の実績をここに反映できます。"
        }
        if minutes < 10 {
            return "直近7日のマインドフルネスは\(minutes.formatted(.number.precision(.fractionLength(0))))分です。まず1〜3分から始められます。"
        }
        return "直近7日のマインドフルネスは\(minutes.formatted(.number.precision(.fractionLength(0))))分です。無理のない範囲で継続しましょう。"
    }

    private var latestMeasurementText: String {
        guard let date = model.snapshot.analysis.latestDate else { return "HRV未記録" }
        let relative = date.formatted(.relative(presentation: .named))
        return latestMeasurementIsStale ? "HRV記録が古い可能性・\(relative)" : "最新HRV・\(relative)"
    }

    private var hasLowDataQuality: Bool {
        (model.snapshot.analysis.dataQualityScore ?? 100) < 60
    }

    private var dataQualityReasonSummary: String {
        guard let reasons = model.snapshot.analysis.dataQualityReasons, !reasons.isEmpty else {
            return "記録を続けると比較精度が上がります。"
        }
        return reasons.prefix(2).joined(separator: "。") + "。"
    }

    private var latestMeasurementIsStale: Bool {
        model.snapshot.latestMeasurementIsStale
    }

    private var dashboardTrend: TrendAssessment {
        AnalyticsEngine.assessTrend(daily: dashboardTrendDaily)
    }

    private var trendIcon: String {
        switch dashboardTrend.direction {
        case .rising: return "arrow.up.right"
        case .stable: return "arrow.right"
        case .insufficient: return "clock"
        case .falling: return "arrow.down.right"
        }
    }
}


private struct SetupStepRow: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(spacing: 9) {
            Text("\(number)")
                .font(.caption2.weight(.bold))
                .foregroundStyle(HRVTheme.onAccent)
                .frame(width: 20, height: 20)
                .background(HRVTheme.mint, in: Circle())
            Text(text)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ActionGuidanceRow: View {
    let icon: String
    let title: String
    let detail: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            PremiumIconBadge(systemImage: icon, tint: tint, size: 30)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
