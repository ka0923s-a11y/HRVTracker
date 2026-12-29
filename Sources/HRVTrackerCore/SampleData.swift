import Foundation

public enum SampleData {
    public static func samples(days: Int = 45, referenceDate: Date = Date(), calendar: Calendar = .current) -> [HRVSample] {
        var result: [HRVSample] = []
        for dayOffset in stride(from: days - 1, through: 0, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: -dayOffset, to: calendar.startOfDay(for: referenceDate)) else { continue }
            let wave = sin(Double(dayOffset) / 4.3) * 8
            let recoveryDip: Double = dayOffset == 2 ? -16 : 0
            let base = 58 + wave + recoveryDip + Double((dayOffset * 7) % 5)
            for index in 0..<3 {
                let hour = [5, 7, 22][index]
                let minute = [12, 41, 18][index]
                var components = calendar.dateComponents([.year, .month, .day], from: day)
                components.hour = hour
                components.minute = minute + (dayOffset % 11)
                guard let date = calendar.date(from: components) else { continue }
                let jitter = Double(((dayOffset + 1) * (index + 3) * 13) % 9) - 4
                result.append(HRVSample(date: date, milliseconds: max(24, base + jitter)))
            }
        }
        return result.sorted { $0.date < $1.date }
    }

    public static var snapshot: HRVSnapshot {
        let sampleValues = samples()
        let daily = AnalyticsEngine.dailyAggregates(from: sampleValues)
        let restingSeries = daily.enumerated().map { index, day in
            MetricPoint(
                date: day.date.addingTimeInterval(8 * 3600),
                value: max(48, 76 - day.mean * 0.28 + Double(index % 3) - 1)
            )
        }
        let sleepNights = daily.enumerated().map { index, day in
            let hours = max(4.8, min(8.8, 4.6 + day.mean / 18 + Double(index % 4) * 0.12))
            return SleepNight(
                start: day.date.addingTimeInterval(-4 * 3600),
                end: day.date.addingTimeInterval(-4 * 3600 + hours * 3600),
                hours: hours
            )
        }
        return AnalyticsEngine.makeSnapshot(
            samples: sampleValues,
            restingHeartRate: restingSeries.last?.value,
            respiratoryRate: 13.8,
            respiratoryRateRecordedAt: sleepNights.last?.end.addingTimeInterval(-3_600),
            sleepHours: sleepNights.last?.hours,
            mindfulMinutes: 8,
            workoutMinutes7: 146,
            restingHeartRateSeries: restingSeries,
            sleepNights: sleepNights
        )
    }
}
