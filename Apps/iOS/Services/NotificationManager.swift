import Foundation
import UserNotifications
import HRVTrackerCore

enum NotificationManager {
    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func scheduleMorningInsight(snapshot: HRVSnapshot, hour: Int = 7) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["hrv.morning-insight"])

        let content = UNMutableNotificationContent()
        content.title = "今日の回復スコア: \(HRVFormatting.score(snapshot.analysis.recoveryScore))"
        content.body = snapshot.insights.first?.message ?? snapshot.analysis.recoveryBand.guidance
        content.sound = .default

        var components = DateComponents()
        components.hour = hour
        components.minute = 15
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: "hrv.morning-insight", content: content, trigger: trigger)
        try? await center.add(request)
    }

    static func disableMorningInsight() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["hrv.morning-insight"])
    }
}
