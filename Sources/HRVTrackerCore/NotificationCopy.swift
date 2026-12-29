import Foundation

public enum NotificationCopy {
    public static func morningBody(snapshot: HRVSnapshot?, isDemoData: Bool, now: Date = Date()) -> String {
        guard let snapshot, snapshot.analysis.hasData else {
            return "最新のHRVと回復スコアをチェックしましょう。記録がない場合はApple Watchでの計測後に更新されます。"
        }
        let analysis = snapshot.analysis
        if let latest = analysis.latestDate, now.timeIntervalSince(latest) > 36 * 3_600, !isDemoData {
            return "最新のHRV記録は" + latest.formatted(date: .abbreviated, time: .omitted) + "です。古い数値を今日の状態と判断せず、Apple Watchでの計測後にアプリを更新してください。"
        }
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
        return (isDemoData ? "デモ: " : "") + parts.joined(separator: "・") + "。詳しい行動目安をアプリで確認できます。"
    }
}
