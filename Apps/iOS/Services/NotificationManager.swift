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
            UserDefaults.standard.set(HRVAppCommand.todayTab, forKey: HRVAppCommand.mainTabSelectionKey)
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

        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let nextFireDate = Calendar.current.nextDate(after: Date(), matching: components, matchingPolicy: .nextTime, repeatedTimePolicy: .first, direction: .forward)

        let content = UNMutableNotificationContent()
        content.title = "今日のコンディションを確認"
        content.body = notificationBody(snapshot: includeMetrics ? snapshot : nil, isDemoData: isDemoData, now: nextFireDate ?? Date())
        content.sound = .default

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: !includeMetrics)
        let request = UNNotificationRequest(identifier: "hrv.morning-insight", content: content, trigger: trigger)
        try? await center.add(request)
    }


    private static func notificationBody(snapshot: HRVSnapshot?, isDemoData: Bool, now: Date) -> String {
        NotificationCopy.morningBody(snapshot: snapshot, isDemoData: isDemoData, now: now)
    }


    static func disableMorningInsight() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["hrv.morning-insight"])
    }
}
