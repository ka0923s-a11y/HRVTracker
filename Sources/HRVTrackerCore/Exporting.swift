import Foundation

public enum HRVExport {
    public static func csv(snapshot: HRVSnapshot, isDemoData: Bool = false, timeZone: TimeZone = .current) -> String {
        let aggregationTimeZone = snapshot.aggregationTimeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? timeZone
        var rows = ["date,mean_ms,min_ms,max_ms,sample_count,morning_mean_ms,measurement_mode,data_mode,timezone,generated_at_utc"]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = aggregationTimeZone
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = aggregationTimeZone
        formatter.dateFormat = "yyyy-MM-dd"
        let posix = Locale(identifier: "en_US_POSIX")
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        let generatedAtUTC = isoFormatter.string(from: snapshot.generatedAt)

        for day in snapshot.daily.sorted(by: { $0.date < $1.date }) {
            let morning = day.morningMean.map { String(format: "%.2f", locale: posix, $0) } ?? ""
            rows.append([
                day.dayKey ?? formatter.string(from: day.date),
                String(format: "%.2f", locale: posix, day.mean),
                String(format: "%.2f", locale: posix, day.minimum),
                String(format: "%.2f", locale: posix, day.maximum),
                String(day.sampleCount),
                morning,
                day.morningMean == nil ? "all_day" : "morning",
                isDemoData ? "demo" : "measured",
                aggregationTimeZone.identifier,
                generatedAtUTC
            ].joined(separator: ","))
        }
        return rows.joined(separator: "\n") + "\n"
    }

    public static func measurementsCsv(snapshot: HRVSnapshot, isDemoData: Bool = false, timeZone: TimeZone = .current) -> String {
        let aggregationTimeZone = snapshot.aggregationTimeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? timeZone
        var rows = ["recorded_at_local,recorded_at_utc,day_key,hrv_ms,source,source_identifier,data_mode,timezone"]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = aggregationTimeZone
        let localFormatter = DateFormatter()
        localFormatter.calendar = calendar
        localFormatter.locale = Locale(identifier: "en_US_POSIX")
        localFormatter.timeZone = aggregationTimeZone
        localFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSSSSS"
        let posix = Locale(identifier: "en_US_POSIX")
        let utcFormatter = DateFormatter()
        utcFormatter.calendar = Calendar(identifier: .gregorian)
        utcFormatter.locale = posix
        utcFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        utcFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"

        for sample in (snapshot.samples ?? []).sorted(by: { $0.date < $1.date }) where sample.milliseconds.isFinite && sample.milliseconds > 0 {
            rows.append([
                csvField(localFormatter.string(from: sample.date)),
                csvField(utcFormatter.string(from: sample.date)),
                csvField(AnalyticsEngine.isoDayKey(for: sample.date, calendar: calendar)),
                String(format: "%.2f", locale: posix, sample.milliseconds),
                csvField(sample.sourceName, protectsSpreadsheetFormulas: true),
                csvField(sample.sourceIdentifier ?? "", protectsSpreadsheetFormulas: true),
                isDemoData ? "demo" : "measured",
                csvField(aggregationTimeZone.identifier)
            ].joined(separator: ","))
        }
        return rows.joined(separator: "\n") + "\n"
    }

    private static func csvField(_ rawValue: String, protectsSpreadsheetFormulas: Bool = false) -> String {
        var value = rawValue
        if protectsSpreadsheetFormulas,
           let firstMeaningfulCharacter = value.drop(while: { $0.isWhitespace }).first,
           "=+-@".contains(firstMeaningfulCharacter) {
            value = "'" + value
        }
        guard value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r") else {
            return value
        }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    public static func analysisMarkdown(snapshot: HRVSnapshot, isDemoData: Bool = false) -> String {
        let analysis = snapshot.analysis
        let recoveryText = analysis.hasData ? "\(HRVFormatting.score(analysis.recoveryScore)) / 100 (\(analysis.recoveryBand.displayName))" : "—"
        let insights = snapshot.insights.isEmpty ? "- インサイトはまだありません。記録を続けると表示されます。" : snapshot.insights.map { "- **\($0.title)**: \($0.message)" }.joined(separator: "\n")
        let measurement = AnalyticsEngine.measurementConsistency(daily: snapshot.daily, withinDays: 14, endingAt: snapshot.generatedAt)
        let latestMeasurementMode = snapshot.daily.last.map { $0.morningMean == nil ? "全日平均" : "午前4〜10時優先" } ?? "—"
        let measurementCoverage = measurement.morningCoverage.map { HRVFormatting.percent($0 * 100, signed: false) } ?? "—"
        let aggregationTimeZone = snapshot.aggregationTimeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? .current
        var measurementCalendar = Calendar.current
        measurementCalendar.timeZone = aggregationTimeZone
        let measurementTimeDistribution = AnalyticsEngine.measurementTimeDistribution(samples: snapshot.samples ?? [], calendar: measurementCalendar)
        let measurementTimeDistributionText = measurementTimeDistribution.isEmpty
            ? "- 個別測定がないため集計できません"
            : measurementTimeDistribution.map { bucket in
                "- \(bucket.title)（\(bucket.rangeDescription)）: \(bucket.sampleCount)件・" + HRVFormatting.percent(bucket.ratio * 100, signed: false) + "・平均 " + HRVFormatting.milliseconds(bucket.mean)
            }.joined(separator: "\n")
        let measurementSourceDistribution = AnalyticsEngine.measurementSourceDistribution(samples: snapshot.samples ?? [])
        let measurementSourceDistributionText = measurementSourceDistribution.isEmpty
            ? "- 個別測定がないため集計できません"
            : measurementSourceDistribution.map { source in
                let identifierText = source.sourceIdentifier.map { "・ID " + $0 } ?? ""
                return "- \(source.sourceName)\(identifierText): \(source.sampleCount)件・" + HRVFormatting.percent(source.ratio * 100, signed: false) + "・平均 " + HRVFormatting.milliseconds(source.mean) + "・最新 " + HRVFormatting.compactDate(source.latestAt)
            }.joined(separator: "\n")
        let weekly = AnalyticsEngine.weeklyComparison(daily: snapshot.daily, endingAt: snapshot.generatedAt)
        let rhythm = AnalyticsEngine.weekdayWeekendComparison(daily: snapshot.daily, endingAt: snapshot.generatedAt)
        let baselineMaturity = AnalyticsEngine.baselineMaturity(daily: snapshot.daily, endingAt: snapshot.generatedAt)
        let recentSleep = Array((snapshot.sleepNights ?? []).sorted { $0.end < $1.end }.suffix(7))
        let recentSleepAverage = Statistics.mean(recentSleep.map(\.hours))
        let bedtimeVariability = AnalyticsEngine.bedtimeVariabilityMinutes(sleepNights: recentSleep)
        let sleepDurationVariability = AnalyticsEngine.sleepDurationVariabilityHours(sleepNights: recentSleep)
        let latestSleep = recentSleep.last
        let latestSleepRecordDate = snapshot.sleepNights?
            .filter { $0.hours.isFinite && $0.hours > 0 && $0.end > $0.start }
            .map(\.end)
            .max()
        let latestRestingHeartRateDate = AnalyticsEngine.latestMetricPoint(snapshot.restingHeartRateSeries ?? [])?.date
        let orderedDaily = snapshot.daily.sorted { $0.date < $1.date }
        let firstRecordDate = orderedDaily.first?.date
        let lastRecordDate = orderedDaily.last?.date
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        let baselineRemainingText = baselineMaturity.isComplete ? "完了" : "\(baselineMaturity.daysRemaining)日"
        return """
        # HRVTracker 詳細レポート

        生成日時: \(HRVFormatting.compactDate(snapshot.generatedAt))
        \(isDemoData ? "\n> **デモデータ**: このレポートの数値は架空のサンプルであり、実測値ではありません。\n" : "")

        ## エクスポート情報
        - 生成日時（UTC）: \(isoFormatter.string(from: snapshot.generatedAt))
        - タイムゾーン: \(aggregationTimeZone.identifier)
        - 集計期間: \(firstRecordDate.map { HRVFormatting.dayDate($0) } ?? "—") 〜 \(lastRecordDate.map { HRVFormatting.dayDate($0) } ?? "—")
        - CSVの空欄: 午前帯の記録がない日の `morning_mean_ms` は空欄です
        - 測定CSV: 個別HRVの正確な記録時刻・提供元・提供元識別子を含みます
        - 注意: 共有ファイルには健康関連の集計値が含まれます。共有先での保管・転送に注意してください

        ## 概要
        - データモード: \(isDemoData ? "デモ" : "実測")
        - データソース: \(snapshot.healthExportImportedAt == nil ? "HealthKit直接読み込み" : "ヘルスケア書き出しXML")
        - 回復スコア: \(recoveryText)
        - 最新HRV: \(HRVFormatting.milliseconds(analysis.latestMilliseconds))
        - 最新HRV記録: \(HRVFormatting.compactDate(analysis.latestDate))
        - 記録日数: \(analysis.dayCount)日
        - HRVサンプル数: \(analysis.sampleCount)件
        - 28日ベースライン: \(HRVFormatting.milliseconds(analysis.baseline28))
        - ベースライン差: \(HRVFormatting.percent(analysis.deltaPercent))
        - トレンド: \(analysis.trend.displayName)
        - 変動係数: \(HRVFormatting.percent(analysis.volatilityPercent, signed: false))
        - 一貫性: \(HRVFormatting.percent(analysis.consistencyPercent, signed: false))
        - データ信頼性: \(HRVFormatting.percent(analysis.dataQualityScore, signed: false))

        ## データ信頼性の内訳
        - 記録カバー率: \(qualityPointsText(analysis.dataCoveragePoints, maximum: 45))
        - 測定頻度: \(qualityPointsText(analysis.dataFrequencyPoints, maximum: 25))
        - 新しさ: \(qualityPointsText(analysis.dataRecencyPoints, maximum: 30))

        ## ベースライン成熟度
        - 段階: \(baselineMaturity.stage.displayName)
        - 記録済みの比較日数: \(baselineMaturity.countText)
        - 最短残り: \(baselineRemainingText)（毎日記録できた場合）
        - 解釈: \(baselineMaturity.detail)
        - 次にすること: \(baselineMaturity.nextAction)

        ## 回復スコアの内訳
        - 基準値: 52点
        - ベースライン差: \(pointsText(analysis.baselineDeltaPoints))
        - 通常との差（Zスコア）: \(pointsText(analysis.zScorePoints))
        - 14日の傾き: \(pointsText(analysis.trendSlopePoints))
        - ばらつきによる減点: \(pointsText(analysis.volatilityPenaltyPoints))

        ## 週次比較
        - 直近7日平均: \(HRVFormatting.milliseconds(weekly.currentMean))
        - 前の7日平均: \(HRVFormatting.milliseconds(weekly.previousMean))
        - 変化率: \(weekly.hasEnoughData ? HRVFormatting.percent(weekly.deltaPercent) : "—")
        - 比較に使えた記録日数: 直近\(weekly.currentDayCount)日・前週\(weekly.previousDayCount)日
        - 直近7日の範囲: 記録済みの当日を含みます

        ## 平日/週末リズム
        - 平日平均（直近28日）: \(HRVFormatting.milliseconds(rhythm.weekdayMean))
        - 週末平均（直近28日）: \(HRVFormatting.milliseconds(rhythm.weekendMean))
        - 週末−平日: \(rhythm.hasEnoughData ? HRVFormatting.percent(rhythm.deltaPercent) : "—")
        - 比較に使えた記録日数: 平日\(rhythm.weekdayDayCount)日・週末\(rhythm.weekendDayCount)日
        - 平日/週末の範囲: 未完了の当日は除外します

        ## 測定条件
        - 午前帯で比較できる日: \(measurement.morningDayCount)/\(measurement.recordedDayCount)日（\(measurementCoverage)）
        - 最新値の比較方法: \(latestMeasurementMode)
        - 記録密度: \(measurement.averageSamplesPerRecordedDay.map { $0.formatted(.number.precision(.fractionLength(1))) + " 件/記録日" } ?? "—")
        - 午前優先と全日平均の混在: \(measurement.mixedMeasurementModes ? "あり" : "なし")

        ## 測定時間帯の傾向
        \(measurementTimeDistributionText)

        ## 測定の提供元
        \(measurementSourceDistributionText)

        ## 睡眠履歴
        - 直近7夜平均: \(HRVFormatting.hours(recentSleepAverage))
        - 6時間未満の夜: \(recentSleep.isEmpty ? "—" : "\(recentSleep.filter { $0.hours < 6 }.count)夜")
        - 最新の睡眠: \(latestSleep.map { HRVFormatting.hours($0.hours) + "（就寝" + timeText($0.start) + "・起床" + timeText($0.end) + "）" } ?? "—")
        - 就寝時刻ばらつき: \(bedtimeVariability.map { "±" + $0.formatted(.number.precision(.fractionLength(0))) + "分" } ?? "—")
        - 睡眠時間ばらつき: \(sleepDurationVariability.map { "±" + $0.formatted(.number.precision(.fractionLength(1))) + "時間" } ?? "—")

        ## 関連指標
        - 睡眠相関: \(analysis.sleepCorrelation.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "—")
        - 安静時心拍相関: \(analysis.restingHeartRateCorrelation.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "—")
        - 昨夜の睡眠: \(metricText(HRVFormatting.hours(snapshot.sleepHours), hasValue: snapshot.sleepHours != nil, unavailable: snapshot.isMetricUnavailable(.sleepHours)))
        - 睡眠の最新記録: \(HRVFormatting.compactDate(latestSleepRecordDate))
        - 安静時心拍: \(metricText(snapshot.restingHeartRate.map { $0.formatted(.number.precision(.fractionLength(0))) + " 拍/分" }, hasValue: snapshot.restingHeartRate != nil, unavailable: snapshot.isMetricUnavailable(.restingHeartRate)))
        - 安静時心拍の最新記録: \(HRVFormatting.compactDate(latestRestingHeartRateDate))
        - 呼吸数: \(metricText(snapshot.respiratoryRate.map { $0.formatted(.number.precision(.fractionLength(1))) + " 回/分" }, hasValue: snapshot.respiratoryRate != nil, unavailable: snapshot.isMetricUnavailable(.respiratoryRate)))
        - 呼吸数の最新記録: \(HRVFormatting.compactDate(snapshot.respiratoryRateRecordedAt))
        - 7日運動時間: \(metricText(snapshot.workoutMinutes7.map { $0.formatted(.number.precision(.fractionLength(0))) + " 分" }, hasValue: snapshot.workoutMinutes7 != nil, unavailable: snapshot.isMetricUnavailable(.workoutMinutes)))
        - 7日マインドフルネス: \(metricText(snapshot.mindfulMinutes.map { $0.formatted(.number.precision(.fractionLength(0))) + " 分" }, hasValue: snapshot.mindfulMinutes != nil, unavailable: snapshot.isMetricUnavailable(.mindfulMinutes)))

        ## インサイト
        \(insights)

        ## 解釈上の注意
        - 相関係数は因果関係を示しません。睡眠・心拍・運動以外の要因や測定条件も影響します。
        - 14日の傾きは継続的な方向の目安であり、未来の体調を予測するものではありません。
        - HRVは測定時間帯で変わります。午前帯優先と全日平均が混在する期間の短期的な差は慎重に解釈してください。
        - 提供元や記録方法が変わると測定条件も変わることがあります。提供元別の平均差だけで回復の良し悪しを判断しないでください。
        - 平日/週末の差は生活リズムの違いを示すもので、高い・低いだけで良し悪しは判断できません。
        - 睡眠時間は睡眠区間だけを合計します。途中覚醒やベッドにいた区間は分割睡眠を同じ夜へ結ぶ判断に使い、睡眠時間には含めません。
        - 日中の仮眠は夜間睡眠に含めません。覚醒区間を持たない簡易入力では、中断した睡眠が別々に集計されることがあります。
        - 日付と午前帯の判定は生成時のデバイスタイムゾーンに基づきます。旅行後は過去データの時間帯分類が変わって見えることがあります。

        > 本レポートは医療診断ではありません。体調不良や症状がある場合は医療専門家に相談してください。
        """
    }


    private static func timeText(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute())
    }

    private static func qualityPointsText(_ points: Double?, maximum: Double) -> String {
        guard let points else { return "不足（\(Int(maximum))点満点）" }
        return points.formatted(.number.precision(.fractionLength(0...1))) + "/\(Int(maximum))点"
    }

    private static func pointsText(_ points: Double?) -> String {
        guard let points else { return "不足" }
        let number = points.formatted(.number.precision(.fractionLength(1)))
        return points > 0 ? "+" + number + "点" : number + "点"
    }

    private static func metricText(_ text: String?, hasValue: Bool, unavailable: Bool) -> String {
        if unavailable {
            return hasValue ? (text ?? "—") + "（前回値）" : "—（取得失敗）"
        }
        return text ?? "—"
    }
}
