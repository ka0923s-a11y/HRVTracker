import Foundation

public struct SleepInterval: Codable, Hashable, Sendable {
    public var start: Date
    public var end: Date
    public var isAsleep: Bool

    public init(start: Date, end: Date, isAsleep: Bool = true) {
        self.start = start
        self.end = end
        self.isAsleep = isAsleep
    }
}

public enum SleepEpisodeBuilder {
    public static let defaultMaximumGap: TimeInterval = 45 * 60

    public static func episodes(
        from intervals: [SleepInterval],
        maximumGap: TimeInterval = defaultMaximumGap
    ) -> [[SleepInterval]] {
        let sortedIntervals = intervals
            .filter { $0.end > $0.start }
            .sorted { $0.start < $1.start }

        var episodes: [[SleepInterval]] = []
        var currentEpisode: [SleepInterval] = []
        var currentEpisodeEnd: Date?

        for interval in sortedIntervals {
            if let episodeEnd = currentEpisodeEnd, interval.start <= episodeEnd.addingTimeInterval(maximumGap) {
                currentEpisode.append(interval)
                currentEpisodeEnd = max(episodeEnd, interval.end)
            } else {
                if !currentEpisode.isEmpty {
                    episodes.append(currentEpisode)
                }
                currentEpisode = [interval]
                currentEpisodeEnd = interval.end
            }
        }
        if !currentEpisode.isEmpty {
            episodes.append(currentEpisode)
        }
        return episodes
    }

    public static func nightsByWakeDay(
        from intervals: [SleepInterval],
        calendar: Calendar = .current,
        maximumGap: TimeInterval = defaultMaximumGap
    ) -> [Date: [SleepInterval]] {
        var intervalsByDay: [Date: [SleepInterval]] = [:]
        for episode in episodes(from: intervals, maximumGap: maximumGap) where isNighttimeEpisode(episode, calendar: calendar) {
            let asleepIntervals = episode.filter(\.isAsleep)
            guard let episodeEnd = asleepIntervals.map(\.end).max() else { continue }
            let day = calendar.startOfDay(for: episodeEnd)
            intervalsByDay[day, default: []].append(contentsOf: asleepIntervals)
        }
        return intervalsByDay
    }

    private static func isNighttimeEpisode(_ episode: [SleepInterval], calendar: Calendar) -> Bool {
        let asleepIntervals = episode.filter(\.isAsleep)
        guard let start = asleepIntervals.map(\.start).min(), let end = asleepIntervals.map(\.end).max() else { return false }
        let asleepSeconds = Statistics.mergedDuration(asleepIntervals)
        guard asleepSeconds >= 3_600 else { return false }
        let crossesMidnight = calendar.startOfDay(for: start) != calendar.startOfDay(for: end)
        let startComponents = calendar.dateComponents([.hour, .minute], from: start)
        let endComponents = calendar.dateComponents([.hour, .minute], from: end)
        let startHour = Double(startComponents.hour ?? 0) + Double(startComponents.minute ?? 0) / 60
        let endHour = Double(endComponents.hour ?? 0) + Double(endComponents.minute ?? 0) / 60
        let coreOvernightSleep = startHour <= 4 && endHour <= 12
        return crossesMidnight || coreOvernightSleep
    }
}
