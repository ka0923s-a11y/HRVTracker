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
        var precedingNonNightEpisodes: [[SleepInterval]] = []

        for episode in episodes(from: intervals, maximumGap: maximumGap) {
            guard isNighttimeEpisode(episode, calendar: calendar) else {
                precedingNonNightEpisodes.append(episode)
                continue
            }
            guard let episodeEnd = episode.map(\.end).max() else { continue }
            let day = calendar.startOfDay(for: episodeEnd)
            var nightIntervals: [SleepInterval] = []
            for precedingEpisode in precedingNonNightEpisodes where isNighttimeFragment(precedingEpisode, wakeDay: day, calendar: calendar) {
                nightIntervals.append(contentsOf: precedingEpisode)
            }
            nightIntervals.append(contentsOf: episode)
            intervalsByDay[day, default: []].append(contentsOf: nightIntervals)
            precedingNonNightEpisodes.removeAll()
        }
        return intervalsByDay
    }

    private static func isNighttimeFragment(_ episode: [SleepInterval], wakeDay: Date, calendar: Calendar) -> Bool {
        guard let end = episode.map(\.end).max() else { return false }
        let endDay = calendar.startOfDay(for: end)
        let components = calendar.dateComponents([.hour, .minute], from: end)
        let endHour = Double(components.hour ?? 0) + Double(components.minute ?? 0) / 60
        let daysBeforeWakeDay = calendar.dateComponents([.day], from: endDay, to: wakeDay).day ?? 0
        return (daysBeforeWakeDay == 1 && endHour >= 21) || (endDay == wakeDay && endHour <= 4)
    }

    private static func isNighttimeEpisode(_ episode: [SleepInterval], calendar: Calendar) -> Bool {
        guard let start = episode.map(\.start).min(), let end = episode.map(\.end).max() else { return false }
        let asleepSeconds = Statistics.mergedDuration(episode)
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
