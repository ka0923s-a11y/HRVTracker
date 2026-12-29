import Foundation

public enum NotificationCopy {
    public static func morningBody(snapshot: HRVSnapshot?, isDemoData: Bool) -> String {
        guard let snapshot, snapshot.analysis.hasData else {
            return "最新のHRVと回復スコアをチェックしましょう。記録がない場合はApple Watchでの計測後に更新されます。"
        }
        let analysis = snapshot.analysis
        var parts = [
            "回復" + HRVFormatting.score(analysis.recoveryScore),
            "HRV" + HRVFormatting.milliseconds(analysis.latestMilliseconds)
        ]
        if let delta = analysis.deltaPercent {
            parts.append("28日差" + HRVFormatting.percent(delta))
        }
        if let latest = analysis.latestDate {
            parts.append("記録" + latest.formatted(date: .abbreviated, time: .omitted))
        }
        let baselineMaturity = AnalyticsEngine.baselineMaturity(daily: snapshot.daily, endingAt: snapshot.generatedAt)
        if !snapshot.daily.isEmpty && !baselineMaturity.isComplete {
            parts.append("基準作成中" + baselineMaturity.countText)
        }
        return (isDemoData ? "デモ: " : "") + parts.joined(separator: "・") + "。記録日を確認し、古い場合は参考扱いにしてください。詳しい行動目安をアプリで確認できます。"
    }
}
