import XCTest
@testable import HRVTrackerCore

final class AnalyticsEngineTests: XCTestCase {
    func testDailyAggregatesUseCalendarDayAndMorningWindow() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        let samples = [
            HRVSample(date: calendar.date(bySettingHour: 6, minute: 0, second: 0, of: day)!, milliseconds: 50),
            HRVSample(date: calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day)!, milliseconds: 70)
        ]

        let daily = AnalyticsEngine.dailyAggregates(from: samples, calendar: calendar)

        XCTAssertEqual(daily.count, 1)
        XCTAssertEqual(daily.first?.mean, 60)
        XCTAssertEqual(daily.first?.minimum, 50)
        XCTAssertEqual(daily.first?.maximum, 70)
        XCTAssertEqual(daily.first?.sampleCount, 2)
        XCTAssertEqual(daily.first?.morningMean, 50)
    }

    func testEmptyAnalysisIsSafe() {
        let analysis = AnalyticsEngine.analyse(samples: [])
        XCTAssertEqual(analysis.recoveryScore, 0)
        XCTAssertEqual(analysis.sampleCount, 0)
        XCTAssertNil(analysis.latestMilliseconds)
        XCTAssertFalse(analysis.hasData)
    }

    func testWindowedDailyUsesDatesRatherThanRecordCount() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let oldDate = calendar.date(byAdding: .day, value: -20, to: reference)!
        let recentDate = calendar.date(byAdding: .day, value: -2, to: reference)!
        let daily = [
            DailyHRV(date: calendar.startOfDay(for: oldDate), mean: 80, minimum: 80, maximum: 80, sampleCount: 1),
            DailyHRV(date: calendar.startOfDay(for: recentDate), mean: 50, minimum: 50, maximum: 50, sampleCount: 1)
        ]

        let result = AnalyticsEngine.windowedDaily(daily, withinDays: 7, endingAt: reference, calendar: calendar)

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.mean, 50)
    }

    func testMergedDurationCountsOverlappingIntervalsOnce() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let duration = Statistics.mergedDuration([
            (start: start, end: start.addingTimeInterval(3_600)),
            (start: start.addingTimeInterval(1_800), end: start.addingTimeInterval(5_400)),
            (start: start.addingTimeInterval(7_200), end: start.addingTimeInterval(8_100))
        ])

        XCTAssertEqual(duration, 6_300, accuracy: 0.001)
    }

    func testSparseRecentMeasurementsDoNotReportStableTrend() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let oldDate = calendar.date(byAdding: .day, value: -30, to: reference)!
        let samples = [HRVSample(date: oldDate, milliseconds: 70)]

        let analysis = AnalyticsEngine.analyse(samples: samples, referenceDate: reference, calendar: calendar)

        XCTAssertEqual(analysis.trend, .insufficient)
    }

    func testFirstDayDoesNotBecomeItsOwnBaseline() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let sample = HRVSample(date: reference, milliseconds: 62)

        let analysis = AnalyticsEngine.analyse(samples: [sample], referenceDate: reference, calendar: calendar)

        XCTAssertNil(analysis.baseline28)
        XCTAssertNil(analysis.deltaPercent)
    }

    func testBaselinePrefersMorningMeasurements() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let day = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -2, to: reference)!)
        let daily = [DailyHRV(date: day, mean: 90, minimum: 40, maximum: 120, sampleCount: 3, morningMean: 55)]

        let values = AnalyticsEngine.trailingValues(from: daily, days: 28, endingBefore: calendar.startOfDay(for: reference), calendar: calendar)

        XCTAssertEqual(values, [55])
    }

    func testBaselineDoesNotUseMeasurementsOutsideWindow() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let oldDate = calendar.date(byAdding: .day, value: -40, to: reference)!
        let daily = [DailyHRV(date: calendar.startOfDay(for: oldDate), mean: 80, minimum: 80, maximum: 80, sampleCount: 1)]

        let values = AnalyticsEngine.trailingValues(from: daily, days: 28, endingBefore: calendar.startOfDay(for: reference), calendar: calendar)

        XCTAssertTrue(values.isEmpty)
    }


    func testTrendUsesMorningAdjustedDailyValues() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        var samples: [HRVSample] = []
        for index in 0..<5 {
            let day = calendar.date(byAdding: .day, value: index - 4, to: today)!
            let morning = calendar.date(bySettingHour: 6, minute: 0, second: 0, of: day)!
            let evening = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: day)!
            samples.append(HRVSample(date: morning, milliseconds: 40 + Double(index) * 10))
            samples.append(HRVSample(date: evening, milliseconds: 100 - Double(index) * 10))
        }

        let analysis = AnalyticsEngine.analyse(samples: samples, referenceDate: reference, calendar: calendar)

        XCTAssertEqual(analysis.trend, .rising)
        XCTAssertGreaterThan(analysis.slopePerDay ?? 0, 5)
    }

    func testSnapshotContainsInsightsAndDailySeries() {
        let snapshot = AnalyticsEngine.makeSnapshot(samples: SampleData.samples(days: 35), sleepHours: 7.5)
        XCTAssertFalse(snapshot.daily.isEmpty)
        XCTAssertFalse(snapshot.insights.isEmpty)
        XCTAssertGreaterThan(snapshot.analysis.recoveryScore, 0)
        XCTAssertLessThanOrEqual(snapshot.analysis.recoveryScore, 100)
    }

    func testDemoSnapshotIncludesCorrelationsAndDataQuality() {
        let snapshot = SampleData.snapshot
        XCTAssertNotNil(snapshot.analysis.sleepCorrelation)
        XCTAssertNotNil(snapshot.analysis.restingHeartRateCorrelation)
        XCTAssertNotNil(snapshot.analysis.dataQualityScore)
        XCTAssertGreaterThan(snapshot.analysis.dataQualityScore ?? 0, 60)
    }

    func testCorrelationsUseAlignedCalendarDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let startDay = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -10, to: reference)!)

        var samples: [HRVSample] = []
        var restingSeries: [MetricPoint] = []
        var sleepNights: [SleepNight] = []
        for index in 0..<10 {
            let day = calendar.date(byAdding: .day, value: index, to: startDay)!
            let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day)!
            samples.append(HRVSample(date: noon, milliseconds: 40 + Double(index) * 2))
            restingSeries.append(MetricPoint(date: noon, value: 70 - Double(index)))
            sleepNights.append(SleepNight(start: day, end: noon, hours: 5.5 + Double(index) * 0.25))
        }

        let snapshot = AnalyticsEngine.makeSnapshot(
            samples: samples,
            restingHeartRateSeries: restingSeries,
            sleepNights: sleepNights,
            referenceDate: reference,
            calendar: calendar
        )

        XCTAssertGreaterThan(snapshot.analysis.sleepCorrelation ?? 0, 0.95)
        XCTAssertLessThan(snapshot.analysis.restingHeartRateCorrelation ?? 0, -0.95)
    }

    func testSparseSnapshotExplainsLowDataQuality() {
        let snapshot = AnalyticsEngine.makeSnapshot(samples: [HRVSample(date: Date(), milliseconds: 55)])
        XCTAssertLessThan(snapshot.analysis.dataQualityScore ?? 100, 75)
        XCTAssertFalse(snapshot.analysis.dataQualityReasons?.isEmpty ?? true)
    }


    func testSleepEpisodesJoinShortGapAcrossMidnight() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let midnight = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let intervals = [
            SleepInterval(start: midnight.addingTimeInterval(-3_600), end: midnight.addingTimeInterval(-900)),
            SleepInterval(start: midnight.addingTimeInterval(-300), end: midnight.addingTimeInterval(7 * 3_600))
        ]

        let episodes = SleepEpisodeBuilder.episodes(from: intervals)
        let nights = SleepEpisodeBuilder.nightsByWakeDay(from: intervals, calendar: calendar)

        XCTAssertEqual(episodes.count, 1)
        XCTAssertEqual(nights[midnight]?.count, 2)
    }

    func testSleepEpisodesSeparateIndependentNapFromNightSleep() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let midnight = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let intervals = [
            SleepInterval(start: midnight.addingTimeInterval(-5 * 3_600), end: midnight.addingTimeInterval(-4 * 3_600)),
            SleepInterval(start: midnight.addingTimeInterval(-2 * 3_600), end: midnight.addingTimeInterval(7 * 3_600))
        ]

        let episodes = SleepEpisodeBuilder.episodes(from: intervals)

        XCTAssertEqual(episodes.count, 2)
        XCTAssertEqual(episodes.first?.count, 1)
        XCTAssertEqual(episodes.last?.count, 1)
    }

    func testSleepEpisodesMergeOverlappingIntervalsAndDropInvalidOnes() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let intervals = [
            SleepInterval(start: start, end: start.addingTimeInterval(3_600)),
            SleepInterval(start: start.addingTimeInterval(1_800), end: start.addingTimeInterval(5_400)),
            SleepInterval(start: start.addingTimeInterval(9_000), end: start.addingTimeInterval(8_000))
        ]

        let episodes = SleepEpisodeBuilder.episodes(from: intervals)

        XCTAssertEqual(episodes.count, 1)
        XCTAssertEqual(episodes.first?.count, 2)
    }


    func testAutomaticMergeRetainsMetricHistoryWhenRefreshSeriesAreEmpty() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let startDay = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -10, to: reference)!)
        var samples: [HRVSample] = []
        var sleepNights: [SleepNight] = []
        var restingSeries: [MetricPoint] = []
        for index in 0..<10 {
            let day = calendar.date(byAdding: .day, value: index, to: startDay)!
            let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day)!
            samples.append(HRVSample(date: noon, milliseconds: 40 + Double(index) * 2))
            sleepNights.append(SleepNight(start: day, end: noon, hours: 5.5 + Double(index) * 0.25))
            restingSeries.append(MetricPoint(date: noon, value: 70 - Double(index)))
        }
        let cached = AnalyticsEngine.makeSnapshot(
            samples: samples,
            restingHeartRateSeries: restingSeries,
            sleepNights: sleepNights,
            referenceDate: reference,
            calendar: calendar
        )
        let emptyRefresh = AnalyticsEngine.makeSnapshot(
            samples: [],
            restingHeartRateSeries: [],
            sleepNights: [],
            referenceDate: reference,
            calendar: calendar
        )

        let merged = emptyRefresh.preservingHRVAndFillingMissingMetrics(from: cached, unavailableMetrics: [.restingHeartRateSeries, .sleepNights])

        XCTAssertEqual(merged.analysis.sampleCount, cached.analysis.sampleCount)
        XCTAssertEqual(merged.analysis.sleepCorrelation, cached.analysis.sleepCorrelation)
        XCTAssertEqual(merged.analysis.restingHeartRateCorrelation, cached.analysis.restingHeartRateCorrelation)
        XCTAssertEqual(merged.sleepNights?.count, cached.sleepNights?.count)
    }


    func testAutomaticMergeClearsMetricsWhenRefreshSucceedsEmpty() {
        let cached = SampleData.snapshot
        let emptyRefresh = AnalyticsEngine.makeSnapshot(samples: [], restingHeartRateSeries: [], sleepNights: [])

        let merged = emptyRefresh.preservingHRVAndFillingMissingMetrics(from: cached)

        XCTAssertEqual(merged.analysis.sampleCount, cached.analysis.sampleCount)
        XCTAssertNil(merged.sleepHours)
        XCTAssertTrue(merged.sleepNights?.isEmpty ?? false)
        XCTAssertTrue(merged.restingHeartRateSeries?.isEmpty ?? false)
        XCTAssertNil(merged.analysis.sleepCorrelation)
        XCTAssertNil(merged.analysis.restingHeartRateCorrelation)
    }

    func testAutomaticMergeRecomputesCorrelationsFromRefreshedMetricHistory() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let startDay = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -10, to: reference)!)
        var samples: [HRVSample] = []
        var originalSleepNights: [SleepNight] = []
        var refreshedSleepNights: [SleepNight] = []
        for index in 0..<10 {
            let day = calendar.date(byAdding: .day, value: index, to: startDay)!
            let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day)!
            samples.append(HRVSample(date: noon, milliseconds: 40 + Double(index) * 2))
            originalSleepNights.append(SleepNight(start: day, end: noon, hours: 5.5 + Double(index) * 0.25))
            refreshedSleepNights.append(SleepNight(start: day, end: noon, hours: 8.0 - Double(index) * 0.25))
        }
        let cached = AnalyticsEngine.makeSnapshot(
            samples: samples,
            sleepNights: originalSleepNights,
            referenceDate: reference,
            calendar: calendar
        )
        let metricOnlyRefresh = AnalyticsEngine.makeSnapshot(
            samples: [],
            sleepNights: refreshedSleepNights,
            referenceDate: reference,
            calendar: calendar
        )

        let merged = metricOnlyRefresh.preservingHRVAndFillingMissingMetrics(from: cached)

        XCTAssertEqual(merged.analysis.sampleCount, cached.analysis.sampleCount)
        XCTAssertNotEqual(merged.analysis.sleepCorrelation, cached.analysis.sleepCorrelation)
        XCTAssertLessThan(merged.analysis.sleepCorrelation ?? 1, -0.9)
    }


    func testRemoteSnapshotReplacesEmptyLocalSnapshotEvenWhenOlder() {
        let empty = AnalyticsEngine.makeSnapshot(samples: [], referenceDate: Date())
        let remote = SampleData.snapshot

        XCTAssertTrue(empty.shouldReplaceWithRemoteSnapshot(remote))
    }

    func testRemoteSnapshotMustCoverExistingDatesBeforeReplacing() {
        let local = SampleData.snapshot
        var incompleteRemote = local
        incompleteRemote.generatedAt = local.generatedAt.addingTimeInterval(60)
        incompleteRemote.daily.removeFirst()
        var coveringRemote = local
        coveringRemote.generatedAt = local.generatedAt.addingTimeInterval(60)

        XCTAssertFalse(local.shouldReplaceWithRemoteSnapshot(incompleteRemote))
        XCTAssertTrue(local.shouldReplaceWithRemoteSnapshot(coveringRemote))
    }

    func testSnapshotRoundTripsThroughJSON() throws {
        let original = SampleData.snapshot
        let data = try JSONEncoder.hrvEncoder.encode(original)
        let decoded = try JSONDecoder.hrvDecoder.decode(HRVSnapshot.self, from: data)
        XCTAssertEqual(decoded.analysis.sampleCount, original.analysis.sampleCount)
        XCTAssertEqual(decoded.daily.count, original.daily.count)
        XCTAssertEqual(decoded.workoutMinutes7, original.workoutMinutes7)
        XCTAssertEqual(decoded.analysis.dataQualityScore, original.analysis.dataQualityScore)
    }
}
