import Foundation
import HRVTrackerCore

private enum MetricOutcome<T: Sendable>: Sendable {
    case success(T)
    case failure
}

public enum HealthSnapshotBuilder {
    public static func makeSnapshot(service: any HealthDataServicing, days: Int = 180, referenceDate: Date = Date()) async throws -> HRVSnapshotFetchResult {
        async let samplesFetch = service.fetchHRVSamples(days: days)
        async let respiratoryFetch = outcome { try await service.latestRespiratoryRate() }
        async let mindfulFetch = outcome { try await service.mindfulMinutes(days: 7) }
        async let restingSeriesFetch = outcome { try await service.fetchRestingHeartRateSeries(days: days) }
        async let sleepNightsFetch = outcome { try await service.fetchSleepNights(days: days) }
        async let workoutFetch = outcome { try await service.workoutMinutes(days: 7) }

        let samples = try await samplesFetch
        var unavailableMetrics: Set<SnapshotMetricKind> = []

        var respiratory: Double?
        var respiratoryRecordedAt: Date?
        switch await respiratoryFetch {
        case .success(let value):
            respiratory = value?.value
            respiratoryRecordedAt = value?.date
        case .failure: unavailableMetrics.insert(.respiratoryRate)
        }

        var mindful: Double?
        switch await mindfulFetch {
        case .success(let value): mindful = value
        case .failure: unavailableMetrics.insert(.mindfulMinutes)
        }

        var resting: Double?
        var restingSeries: [MetricPoint]?
        switch await restingSeriesFetch {
        case .success(let value):
            restingSeries = value
            let recentRestingValues: [MetricPoint]
            if let cutoff = Calendar.current.date(byAdding: .day, value: -14, to: referenceDate) {
                recentRestingValues = value.filter { $0.date >= cutoff }
            } else {
                recentRestingValues = value
            }
            resting = AnalyticsEngine.latestMetricValue(recentRestingValues)
        case .failure:
            unavailableMetrics.insert(.restingHeartRateSeries)
            unavailableMetrics.insert(.restingHeartRate)
        }

        var sleep: Double?
        var sleepNights: [SleepNight]?
        switch await sleepNightsFetch {
        case .success(let value):
            sleepNights = value
            sleep = AnalyticsEngine.latestSleepHours(sleepNights: value, wakeDayContaining: referenceDate)
        case .failure:
            unavailableMetrics.insert(.sleepNights)
            unavailableMetrics.insert(.sleepHours)
        }

        var workoutMinutes: Double?
        switch await workoutFetch {
        case .success(let value): workoutMinutes = value
        case .failure: unavailableMetrics.insert(.workoutMinutes)
        }

        let snapshot = AnalyticsEngine.makeSnapshot(
            samples: samples,
            restingHeartRate: resting,
            respiratoryRate: respiratory,
            respiratoryRateRecordedAt: respiratoryRecordedAt,
            sleepHours: sleep,
            mindfulMinutes: mindful,
            workoutMinutes7: workoutMinutes,
            restingHeartRateSeries: restingSeries,
            sleepNights: sleepNights,
            referenceDate: referenceDate
        )
        return HRVSnapshotFetchResult(snapshot: snapshot, unavailableMetrics: unavailableMetrics)
    }

    private static func outcome<T: Sendable>(_ operation: @Sendable () async throws -> T) async -> MetricOutcome<T> {
        do {
            return .success(try await operation())
        } catch {
            return .failure
        }
    }
}
