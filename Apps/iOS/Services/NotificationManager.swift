import Foundation
import UserNotifications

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

    static func scheduleMorningInsight(hour: Int, minute: Int) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["hrv.morning-insight"])

        let content = UNMutableNotificationContent()
        content.title = "今日のコンディションを確認"
        content.body = "最新のHRVと回復スコアをチェックしましょう。"
        content.sound = .default

        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: "hrv.morning-insight", content: content, trigger: trigger)
        try? await center.add(request)
    }

    static func disableMorningInsight() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["hrv.morning-insight"])
    }
}
