import Foundation
import UserNotifications

enum NotificationManager {
    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func scheduleMorningInsight(at time: Date) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["hrv.morning-insight"])

        let content = UNMutableNotificationContent()
        content.title = "今日のコンディションを確認"
        content.body = "最新のHRVと回復スコアをチェックしましょう。"
        content.sound = .default

        let components = Calendar.current.dateComponents([.hour, .minute], from: time)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: "hrv.morning-insight", content: content, trigger: trigger)
        try? await center.add(request)
    }

    static func disableMorningInsight() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["hrv.morning-insight"])
    }
}
