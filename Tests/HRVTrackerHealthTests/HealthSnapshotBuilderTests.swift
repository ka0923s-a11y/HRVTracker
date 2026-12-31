import XCTest
@testable import HRVTrackerCore
@testable import HRVTrackerHealth

final class HealthSnapshotBuilderTests: XCTestCase {
    func testSuccessfulSnapshotIncludesAllMetrics() async throws {
        let result = try await HealthSnapshotBuilder.makeSnapshot(service: MockHealthService(), days: 30, referenceDate: Date(timeIntervalSince1970: 1_700_019_600))

        XCTAssertEqual(result.snapshot.analysis.sampleCount, 1)
        XCTAssertEqual(result.snapshot.restingHeartRate, 55)
        XCTAssertEqual(result.snapshot.respiratoryRate, 13.5)
        XCTAssertEqual(result.snapshot.respiratoryRateRecordedAt, Date(timeIntervalSince1970: 1_700_000_000))
        XCTAssertEqual(result.snapshot.sleepHours, 7.25)
        XCTAssertEqual(result.snapshot.mindfulMinutes, 8)
        XCTAssertEqual(result.snapshot.workoutMinutes7, 95)
        XCTAssertEqual(result.snapshot.restingHeartRateSeries?.count, 2)
        XCTAssertEqual(result.snapshot.sleepNights?.count, 2)
        XCTAssertTrue(result.unavailableMetrics.isEmpty)
    }

    func testSecondaryMetricFailureKeepsHRVSnapshotAndMarksMetricUnavailable() async throws {
        let result = try await HealthSnapshotBuilder.makeSnapshot(
            service: MockHealthService(failingMetrics: ["restingHeartRateSeries", "sleepNights"]),
            days: 30,
            referenceDate: Date(timeIntervalSince1970: 1_700_019_600)
        )

        XCTAssertEqual(result.snapshot.analysis.sampleCount, 1)
        XCTAssertNil(result.snapshot.restingHeartRate)
        XCTAssertNil(result.snapshot.sleepNights)
        XCTAssertEqual(result.snapshot.respiratoryRate, 13.5)
        XCTAssertTrue(result.unavailableMetrics.contains(.restingHeartRate))
        XCTAssertTrue(result.unavailableMetrics.contains(.restingHeartRateSeries))
        XCTAssertTrue(result.unavailableMetrics.contains(.sleepNights))
        XCTAssertTrue(result.unavailableMetrics.contains(.sleepHours))
        XCTAssertFalse(result.unavailableMetrics.contains(.respiratoryRate))
    }


    func testRestingHeartRateOlderThanFourteenDaysIsNotShownAsLatest() async throws {
        let referenceDate = Date(timeIntervalSince1970: 1_700_019_600 + 15 * 86_400)

        let result = try await HealthSnapshotBuilder.makeSnapshot(service: MockHealthService(), days: 30, referenceDate: referenceDate)

        XCTAssertNil(result.snapshot.restingHeartRate)
        XCTAssertEqual(result.snapshot.restingHeartRateSeries?.count, 2)
        XCTAssertFalse(result.unavailableMetrics.contains(.restingHeartRate))
    }

    func testHRVFailureIsFatalBecauseSnapshotWouldBeMeaningless() async {
        do {
            _ = try await HealthSnapshotBuilder.makeSnapshot(service: MockHealthService(throwsHRV: true), days: 30, referenceDate: Date(timeIntervalSince1970: 1_700_019_600))
            XCTFail("HRV取得失敗時はスナップショットを返さない必要があります")
        } catch {
            XCTAssertEqual(error as? MockHealthServiceError, .failed)
        }
    }

    func testMissingHealthKitEntitlementErrorIsDetected() {
        let error = NSError(
            domain: "com.apple.healthkit",
            code: 4,
            userInfo: [NSLocalizedDescriptionKey: "Missing com.apple.developer.healthkit entitlement."]
        )
        XCTAssertTrue(isMissingHealthKitEntitlementError(error))
        XCTAssertFalse(isMissingHealthKitEntitlementError(NSError(domain: "com.apple.healthkit", code: 1)))
    }
}

private enum MockHealthServiceError: Error {
    case failed
}

private actor MockHealthService: HealthDataServicing {
    let failingMetrics: Set<String>
    let throwsHRV: Bool

    init(failingMetrics: Set<String> = [], throwsHRV: Bool = false) {
        self.failingMetrics = failingMetrics
        self.throwsHRV = throwsHRV
    }

    func requestAuthorization() async throws -> Bool { true }

    func fetchHRVSamples(days: Int) async throws -> [HRVSample] {
        if throwsHRV { throw MockHealthServiceError.failed }
        return [HRVSample(date: Date(timeIntervalSince1970: 1_700_000_000), milliseconds: 52)]
    }

    func latestRespiratoryRate() async throws -> MetricPoint? {
        if failingMetrics.contains("respiratoryRate") { throw MockHealthServiceError.failed }
        return MetricPoint(date: Date(timeIntervalSince1970: 1_700_000_000), value: 13.5)
    }

    func mindfulMinutes(days: Int) async throws -> Double? {
        try value(for: "mindfulMinutes", returning: 8.0)
    }

    func fetchRestingHeartRateSeries(days: Int) async throws -> [MetricPoint] {
        if failingMetrics.contains("restingHeartRateSeries") { throw MockHealthServiceError.failed }
        return [
            MetricPoint(date: Date(timeIntervalSince1970: 1_699_990_000), value: 56),
            MetricPoint(date: Date(timeIntervalSince1970: 1_700_000_000), value: 55)
        ]
    }

    func fetchSleepNights(days: Int) async throws -> [SleepNight] {
        if failingMetrics.contains("sleepNights") { throw MockHealthServiceError.failed }
        return [
            SleepNight(start: Date(timeIntervalSince1970: 1_699_900_000), end: Date(timeIntervalSince1970: 1_699_926_000), hours: 7.2),
            SleepNight(start: Date(timeIntervalSince1970: 1_699_990_000), end: Date(timeIntervalSince1970: 1_700_016_000), hours: 7.25)
        ]
    }

    func workoutMinutes(days: Int) async throws -> Double? {
        try value(for: "workoutMinutes", returning: 95.0)
    }

    func recordMindfulSession(start: Date, end: Date) async throws {}

    private func value(for metric: String, returning value: Double) throws -> Double? {
        if failingMetrics.contains(metric) { throw MockHealthServiceError.failed }
        return value
    }
}
