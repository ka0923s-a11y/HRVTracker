import Foundation

public struct SleepInterval: Codable, Hashable, Sendable {
    public var start: Date
    public var end: Date

    public init(start: Date, end: Date) {
        self.start = start
        self.end = end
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
        for episode in episodes(from: intervals, maximumGap: maximumGap) {
            guard let episodeEnd = episode.map(\.end).max() else { continue }
            let day = calendar.startOfDay(for: episodeEnd)
            intervalsByDay[day, default: []].append(contentsOf: episode)
        }
        return intervalsByDay
    }
}
