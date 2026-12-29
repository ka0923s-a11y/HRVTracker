import Foundation
import UserNotifications
import HRVTrackerCore

final class HRVNotificationDelegate: NSObject, @preconcurrency UNUserNotificationCenterDelegate {
    static let shared = HRVNotificationDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping @Sendable () -> Void
    ) {
        if response.notification.request.identifier == "hrv.morning-insight" {
            UserDefaults.standard.set(0, forKey: HRVAppCommand.mainTabSelectionKey)
        }
        completionHandler()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping @Sendable (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}

enum NotificationManager {
    static func installDelegate() {
        UNUserNotificationCenter.current().delegate = HRVNotificationDelegate.shared
    }

    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }


    static func refreshMorningInsight(snapshot: HRVSnapshot, isDemoData: Bool) async {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: "morningNotificationsEnabled") else { return }
        let hour = defaults.object(forKey: "morningNotificationHour") == nil ? 7 : defaults.integer(forKey: "morningNotificationHour")
        let minute = defaults.object(forKey: "morningNotificationMinute") == nil ? 15 : defaults.integer(forKey: "morningNotificationMinute")
        await scheduleMorningInsight(
            hour: hour,
            minute: minute,
            snapshot: snapshot,
            isDemoData: isDemoData,
            includeMetrics: defaults.bool(forKey: "morningNotificationIncludesMetrics")
        )
    }

    static func scheduleMorningInsight(hour: Int, minute: Int, snapshot: HRVSnapshot? = nil, isDemoData: Bool = false, includeMetrics: Bool = false) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["hrv.morning-insight"])

        let content = UNMutableNotificationContent()
        content.title = "今日のコンディションを確認"
        content.body = notificationBody(snapshot: includeMetrics ? snapshot : nil, isDemoData: isDemoData)
        content.sound = .default

        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: "hrv.morning-insight", content: content, trigger: trigger)
        try? await center.add(request)
    }


    private static func notificationBody(snapshot: HRVSnapshot?, isDemoData: Bool) -> String {
        guard let snapshot, snapshot.analysis.hasData else {
            return "最新のHRVと回復スコアをチェックしましょう。記録がない場合はApple Watchでの計測後に更新されます。"
        }
        let analysis = snapshot.analysis
        if let latest = analysis.latestDate, Date().timeIntervalSince(latest) > 36 * 3_600, !isDemoData {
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

    static func disableMorningInsight() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["hrv.morning-insight"])
    }
}
