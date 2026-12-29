import Foundation
import HRVTrackerCore

public enum HealthSnapshotBuilder {
    public static func makeSnapshot(service: any HealthDataServicing, days: Int = 180) async throws -> HRVSnapshotFetchResult {
        let samples = try await service.fetchHRVSamples(days: days)
        var unavailableMetrics: Set<SnapshotMetricKind> = []

        var resting: Double?
        do {
            resting = try await service.latestRestingHeartRate()
        } catch {
            unavailableMetrics.insert(.restingHeartRate)
        }

        var respiratory: Double?
        do {
            respiratory = try await service.latestRespiratoryRate()
        } catch {
            unavailableMetrics.insert(.respiratoryRate)
        }

        var sleep: Double?
        do {
            sleep = try await service.sleepHoursLastNight()
        } catch {
            unavailableMetrics.insert(.sleepHours)
        }

        var mindful: Double?
        do {
            mindful = try await service.mindfulMinutes(days: 7)
        } catch {
            unavailableMetrics.insert(.mindfulMinutes)
        }

        var restingSeries: [MetricPoint]?
        do {
            restingSeries = try await service.fetchRestingHeartRateSeries(days: days)
        } catch {
            unavailableMetrics.insert(.restingHeartRateSeries)
        }

        var sleepNights: [SleepNight]?
        do {
            sleepNights = try await service.fetchSleepNights(days: days)
        } catch {
            unavailableMetrics.insert(.sleepNights)
        }

        var workoutMinutes: Double?
        do {
            workoutMinutes = try await service.workoutMinutes(days: 7)
        } catch {
            unavailableMetrics.insert(.workoutMinutes)
        }

        let snapshot = AnalyticsEngine.makeSnapshot(
            samples: samples,
            restingHeartRate: resting,
            respiratoryRate: respiratory,
            sleepHours: sleep,
            mindfulMinutes: mindful,
            workoutMinutes7: workoutMinutes,
            restingHeartRateSeries: restingSeries,
            sleepNights: sleepNights
        )
        return HRVSnapshotFetchResult(snapshot: snapshot, unavailableMetrics: unavailableMetrics)
    }
}
