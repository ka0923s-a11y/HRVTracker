import Foundation

public enum BackgroundRefreshPlanner {
    public static func nextRefreshDate(
        now: Date,
        regularInterval: TimeInterval = 3 * 3_600,
        notificationEnabled: Bool,
        notificationHour: Int,
        notificationMinute: Int,
        notificationLeadTime: TimeInterval = 30 * 60,
        calendar: Calendar = .current
    ) -> Date {
        let regularDate = now.addingTimeInterval(regularInterval)
        guard notificationEnabled, (0...23).contains(notificationHour), (0...59).contains(notificationMinute) else {
            return regularDate
        }

        var components = calendar.dateComponents([.year, .month, .day], from: now)
        components.hour = notificationHour
        components.minute = notificationMinute
        components.second = 0
        guard let todayNotification = calendar.date(from: components) else { return regularDate }
        let nextNotification: Date
        if todayNotification > now {
            nextNotification = todayNotification
        } else {
            guard let tomorrowNotification = calendar.date(byAdding: .day, value: 1, to: todayNotification) else { return regularDate }
            nextNotification = tomorrowNotification
        }

        let leadDate = nextNotification.addingTimeInterval(-notificationLeadTime)
        guard leadDate > now else { return regularDate }
        return min(regularDate, leadDate)
    }
}
