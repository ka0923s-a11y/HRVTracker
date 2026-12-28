import Foundation

public enum SampleData {
    public static func samples(days: Int = 45, referenceDate: Date = Date(), calendar: Calendar = .current) -> [HRVSample] {
        var result: [HRVSample] = []
        for dayOffset in stride(from: days - 1, through: 0, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: -dayOffset, to: calendar.startOfDay(for: referenceDate)) else { continue }
            let wave = sin(Double(dayOffset) / 4.3) * 8
            let recoveryDip = dayOffset == 2 ? -16 : 0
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
        AnalyticsEngine.makeSnapshot(
            samples: samples(),
            restingHeartRate: 57,
            respiratoryRate: 13.8,
            sleepHours: 7.4,
            mindfulMinutes: 8
        )
    }
}
