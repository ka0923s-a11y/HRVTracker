import Foundation

public enum HRVExport {
    public static func csv(snapshot: HRVSnapshot, isDemoData: Bool = false, timeZone: TimeZone = .current) -> String {
        var rows = ["date,mean_ms,min_ms,max_ms,sample_count,morning_mean_ms,data_mode"]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        let posix = Locale(identifier: "en_US_POSIX")

        for day in snapshot.daily {
            let morning = day.morningMean.map { String(format: "%.2f", locale: posix, $0) } ?? ""
            rows.append([
                day.dayKey ?? formatter.string(from: day.date),
                String(format: "%.2f", locale: posix, day.mean),
                String(format: "%.2f", locale: posix, day.minimum),
                String(format: "%.2f", locale: posix, day.maximum),
                String(day.sampleCount),
                morning,
                isDemoData ? "demo" : "measured"
            ].joined(separator: ","))
        }
        return rows.joined(separator: "\n")
    }

    public static func analysisMarkdown(snapshot: HRVSnapshot, isDemoData: Bool = false) -> String {
        let analysis = snapshot.analysis
        let recoveryText = analysis.hasData ? "\(HRVFormatting.score(analysis.recoveryScore)) / 100 (\(analysis.recoveryBand.displayName))" : "—"
        let insights = snapshot.insights.isEmpty ? "- インサイトはまだありません。記録を続けると表示されます。" : snapshot.insights.map { "- **\($0.title)**: \($0.message)" }.joined(separator: "\n")
        return """
        # HRVTracker 詳細レポート

        生成日時: \(HRVFormatting.compactDate(snapshot.generatedAt))
        \(isDemoData ? "\n> **デモデータ**: このレポートの数値は架空のサンプルであり、実測値ではありません。\n" : "")

        ## 概要
        - データモード: \(isDemoData ? "デモ" : "実測")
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

        ## 関連指標
        - 睡眠相関: \(analysis.sleepCorrelation.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "—")
        - 安静時心拍相関: \(analysis.restingHeartRateCorrelation.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "—")
        - 昨夜の睡眠: \(metricText(HRVFormatting.hours(snapshot.sleepHours), hasValue: snapshot.sleepHours != nil, unavailable: snapshot.isMetricUnavailable(.sleepHours)))
        - 安静時心拍: \(metricText(snapshot.restingHeartRate.map { $0.formatted(.number.precision(.fractionLength(0))) + " bpm" }, hasValue: snapshot.restingHeartRate != nil, unavailable: snapshot.isMetricUnavailable(.restingHeartRate)))
        - 呼吸数: \(metricText(snapshot.respiratoryRate.map { $0.formatted(.number.precision(.fractionLength(1))) + " 回/分" }, hasValue: snapshot.respiratoryRate != nil, unavailable: snapshot.isMetricUnavailable(.respiratoryRate)))
        - 7日運動時間: \(metricText(snapshot.workoutMinutes7.map { $0.formatted(.number.precision(.fractionLength(0))) + " 分" }, hasValue: snapshot.workoutMinutes7 != nil, unavailable: snapshot.isMetricUnavailable(.workoutMinutes)))
        - 7日マインドフルネス: \(metricText(snapshot.mindfulMinutes.map { $0.formatted(.number.precision(.fractionLength(0))) + " 分" }, hasValue: snapshot.mindfulMinutes != nil, unavailable: snapshot.isMetricUnavailable(.mindfulMinutes)))

        ## インサイト
        \(insights)

        > 本レポートは医療診断ではありません。体調不良や症状がある場合は医療専門家に相談してください。
        """
    }

    private static func metricText(_ text: String?, hasValue: Bool, unavailable: Bool) -> String {
        if unavailable {
            return hasValue ? (text ?? "—") + "（前回値）" : "—（取得失敗）"
        }
        return text ?? "—"
    }
}
