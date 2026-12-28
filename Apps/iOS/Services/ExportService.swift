import Foundation
import HRVTrackerCore

enum ExportService {
    static func csv(snapshot: HRVSnapshot, isDemoData: Bool = false) -> String {
        var rows = ["date,mean_ms,min_ms,max_ms,sample_count,morning_mean_ms,data_mode"]
        let formatter = ISO8601DateFormatter()
        for day in snapshot.daily {
            let morning = day.morningMean.map(String.init) ?? ""
            rows.append([
                formatter.string(from: day.date),
                String(format: "%.2f", day.mean),
                String(format: "%.2f", day.minimum),
                String(format: "%.2f", day.maximum),
                String(day.sampleCount),
                morning,
                isDemoData ? "demo" : "measured"
            ].joined(separator: ","))
        }
        return rows.joined(separator: "\n")
    }

    static func analysisMarkdown(snapshot: HRVSnapshot, isDemoData: Bool = false) -> String {
        let analysis = snapshot.analysis
        let recoveryText = analysis.hasData ? "\(HRVFormatting.score(analysis.recoveryScore)) / 100 (\(analysis.recoveryBand.displayName))" : "—"
        return """
        # HRVTracker 詳細レポート

        生成日時: \(HRVFormatting.compactDate(snapshot.generatedAt))
        \(isDemoData ? "\n> **デモデータ**: このレポートの数値は架空のサンプルであり、実測値ではありません。\n" : "")

        ## 概要
        - 回復スコア: \(recoveryText)
        - 最新HRV: \(HRVFormatting.milliseconds(analysis.latestMilliseconds))
        - 28日ベースライン: \(HRVFormatting.milliseconds(analysis.baseline28))
        - ベースライン差: \(HRVFormatting.percent(analysis.deltaPercent))
        - トレンド: \(analysis.trend.displayName)
        - 変動係数: \(HRVFormatting.percent(analysis.volatilityPercent, signed: false))
        - 一貫性: \(HRVFormatting.percent(analysis.consistencyPercent, signed: false))
        - データ信頼性: \(HRVFormatting.percent(analysis.dataQualityScore, signed: false))
        - 睡眠相関: \(analysis.sleepCorrelation.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "—")
        - 安静時心拍相関: \(analysis.restingHeartRateCorrelation.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "—")
        - 7日運動時間: \(snapshot.workoutMinutes7.map { $0.formatted(.number.precision(.fractionLength(0))) + " 分" } ?? "—")

        ## インサイト
        \(snapshot.insights.map { "- **\($0.title)**: \($0.message)" }.joined(separator: "\n"))

        > 本レポートは医療診断ではありません。体調不良や症状がある場合は医療専門家に相談してください。
        """
    }
}
