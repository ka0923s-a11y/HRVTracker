import Foundation
import HRVTrackerCore

public enum HealthSnapshotBuilder {
    public static func makeSnapshot(service: any HealthDataServicing, days: Int = 180) async throws -> HRVSnapshot {
        let samples = try await service.fetchHRVSamples(days: days)
        let resting = try? await service.latestRestingHeartRate()
        let respiratory = try? await service.latestRespiratoryRate()
        let sleep = try? await service.sleepHoursLastNight()
        let mindful = try? await service.mindfulMinutes(days: 7)
        let restingSeries = (try? await service.fetchRestingHeartRateSeries(days: days)) ?? []
        let sleepNights = (try? await service.fetchSleepNights(days: days)) ?? []
        let workoutMinutes = try? await service.workoutMinutes(days: 7)

        return AnalyticsEngine.makeSnapshot(
            samples: samples,
            restingHeartRate: resting,
            respiratoryRate: respiratory,
            sleepHours: sleep,
            mindfulMinutes: mindful,
            workoutMinutes7: workoutMinutes,
            restingHeartRateSeries: restingSeries,
            sleepNights: sleepNights
        )
    }
}
