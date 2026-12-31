import XCTest
@testable import HRVTrackerCore

final class AnalyticsEngineTests: XCTestCase {


    func testDailyAggregatesExcludeInvalidMorningValues() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let morning = calendar.date(bySettingHour: 6, minute: 0, second: 0, of: day)!
        let samples = [
            HRVSample(date: morning, milliseconds: 0),
            HRVSample(date: morning.addingTimeInterval(60), milliseconds: .nan),
            HRVSample(date: morning.addingTimeInterval(120), milliseconds: 60),
            HRVSample(date: morning.addingTimeInterval(6 * 3_600), milliseconds: 50)
        ]

        let aggregate = AnalyticsEngine.dailyAggregates(from: samples, calendar: calendar).first

        XCTAssertEqual(aggregate?.morningMean, 60)
        XCTAssertEqual(aggregate?.mean, 55)
    }

    func testInvalidHRVValuesAreExcludedFromAnalysis() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let samples = [
            HRVSample(date: now, milliseconds: 0),
            HRVSample(date: now.addingTimeInterval(60), milliseconds: .nan),
            HRVSample(date: now.addingTimeInterval(120), milliseconds: -.infinity),
            HRVSample(date: now.addingTimeInterval(180), milliseconds: 55)
        ]

        let analysis = AnalyticsEngine.analyse(samples: samples, referenceDate: now)

        XCTAssertEqual(analysis.sampleCount, 1)
        XCTAssertEqual(analysis.latestMilliseconds, 55)
    }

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



    func testTrendSlopeUsesCalendarDaysAcrossDaylightSavingStart() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        guard let start = calendar.date(from: DateComponents(year: 2024, month: 3, day: 8)) else {
            XCTFail("Expected date")
            return
        }
        let daily = (0..<5).map { index in
            let date = calendar.startOfDay(for: calendar.date(byAdding: .day, value: index, to: start)!)
            return DailyHRV(date: date, mean: 50 + Double(index), minimum: 50, maximum: 55, sampleCount: 1, morningMean: 50 + Double(index))
        }

        let assessment = AnalyticsEngine.assessTrend(daily: daily, calendar: calendar)

        XCTAssertEqual(assessment.slopePerDay ?? 0, 1, accuracy: 0.001)
        XCTAssertEqual(assessment.direction, .rising)
    }

    func testTrailingDayStartsRemainNormalizedAcrossDaylightSavingStart() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let reference = calendar.date(from: DateComponents(year: 2024, month: 3, day: 20, hour: 12))!

        let dates = AnalyticsEngine.trailingDayStarts(count: 70, endingAt: reference, calendar: calendar)

        XCTAssertEqual(dates.count, 70)
        XCTAssertEqual(Set(dates).count, 70)
        for date in dates {
            XCTAssertEqual(calendar.component(.hour, from: date), 0)
        }
    }


    func testCalendarWindowsIncludeBoundaryMidnightAcrossDaylightSavingStart() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let reference = calendar.date(from: DateComponents(year: 2024, month: 3, day: 20, hour: 12))!
        let today = calendar.startOfDay(for: reference)
        guard let boundary = AnalyticsEngine.trailingDayStarts(count: 28, endingAt: reference, calendar: calendar).last else {
            XCTFail("Expected boundary day")
            return
        }
        let day = DailyHRV(date: boundary, mean: 55, minimum: 50, maximum: 60, sampleCount: 2)

        XCTAssertEqual(AnalyticsEngine.trailingValues(from: [day], days: 28, endingBefore: today, calendar: calendar), [55])
        XCTAssertEqual(AnalyticsEngine.windowedDaily([day], withinDays: 28, endingAt: reference, calendar: calendar).map(\.date), [boundary])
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





    func testRestingHeartRateWarningUsesPersonalBaseline() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        let series = (1...5).map { offset in
            MetricPoint(date: calendar.date(byAdding: .day, value: -offset, to: today)!, value: 50)
        } + [MetricPoint(date: today, value: 56)]
        var analysis = HRVAnalysis(sampleCount: 4, dayCount: 4)
        analysis.latestMilliseconds = 40
        analysis.latestDate = today
        analysis.deltaPercent = -10
        analysis.recoveryScore = 40

        let insights = AnalyticsEngine.insights(for: analysis, restingHeartRate: 56, restingHeartRateSeries: series, referenceDate: reference, calendar: calendar)
        let warning = insights.first { $0.title == "安静時心拍も高め" }

        XCTAssertNotNil(warning)
        XCTAssertTrue(warning?.message.contains("14日平均比") ?? false)
    }

    func testRestingHeartRateWarningIsSuppressedWhenMeasurementsAreFromDifferentDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        let series = (1...5).map { offset in
            MetricPoint(date: calendar.date(byAdding: .day, value: -offset, to: today)!, value: 50)
        } + [MetricPoint(date: today, value: 56)]
        var analysis = HRVAnalysis(sampleCount: 4, dayCount: 4)
        analysis.latestMilliseconds = 40
        analysis.latestDate = reference.addingTimeInterval(-24 * 3_600)
        analysis.deltaPercent = -10
        analysis.recoveryScore = 40

        let insights = AnalyticsEngine.insights(for: analysis, restingHeartRate: 56, restingHeartRateSeries: series, referenceDate: reference, calendar: calendar)

        XCTAssertFalse(insights.contains { $0.title == "安静時心拍も高め" })
    }

    func testInsightsArePrioritizedBySeverity() {
        var analysis = HRVAnalysis(
            generatedAt: Date(),
            latestMilliseconds: 50,
            baseline28: 60,
            deltaPercent: 0,
            trend: .rising,
            recoveryScore: 40,
            stressScore: 60,
            sampleCount: 10,
            dayCount: 10
        )
        analysis.dataQualityScore = 50

        let insights = AnalyticsEngine.insights(for: analysis, restingHeartRate: 75, daily: [])

        XCTAssertEqual(insights.map(\.severity), [.attention, .positive, .neutral])
        XCTAssertEqual(insights.first?.title, "データの信頼性が不足")
    }

    func testWarningInsightsPrecedeAttentionAndPositiveInsights() {
        var analysis = HRVAnalysis(
            generatedAt: Date(),
            latestMilliseconds: 42,
            baseline28: 60,
            deltaPercent: -12,
            trend: .rising,
            recoveryScore: 40,
            stressScore: 60,
            sampleCount: 10,
            dayCount: 10
        )
        analysis.dataQualityScore = 50

        let insights = AnalyticsEngine.insights(for: analysis, daily: [])

        XCTAssertEqual(insights.map(\.severity), [.warning, .attention, .positive])
        XCTAssertEqual(insights.first?.title, "いつもより負荷が高めです")
    }

    func testHighWorkoutLoadWithLowRecoveryProducesCautionInsight() {
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        var analysis = HRVAnalysis(
            generatedAt: reference,
            latestMilliseconds: 42,
            latestDate: reference,
            baseline28: 60,
            deltaPercent: -10,
            trend: .falling,
            recoveryScore: 42,
            stressScore: 58,
            sampleCount: 10,
            dayCount: 10
        )
        analysis.dataQualityScore = 80

        let insights = AnalyticsEngine.insights(for: analysis, workoutMinutes7: 320, referenceDate: reference)

        XCTAssertTrue(insights.contains { $0.title == "運動負荷と回復不足が重なっています" })
    }

    func testHighWorkoutLoadDoesNotProduceCautionWithoutHRVData() {
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let snapshot = AnalyticsEngine.makeSnapshot(samples: [], workoutMinutes7: 320, referenceDate: reference)

        XCTAssertFalse(snapshot.insights.contains { $0.title == "運動負荷と回復不足が重なっています" })
    }

    func testHighWorkoutLoadDoesNotProduceCautionFromStaleHRV() {
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        var analysis = HRVAnalysis(
            generatedAt: reference,
            latestMilliseconds: 42,
            latestDate: reference.addingTimeInterval(-37 * 3_600),
            baseline28: 60,
            deltaPercent: -10,
            trend: .falling,
            recoveryScore: 42,
            stressScore: 58,
            sampleCount: 10,
            dayCount: 10
        )
        analysis.dataQualityScore = 80

        let insights = AnalyticsEngine.insights(for: analysis, workoutMinutes7: 320, referenceDate: reference)

        XCTAssertFalse(insights.contains { $0.title == "運動負荷と回復不足が重なっています" })
    }

    func testHighWorkoutLoadWithGoodRecoveryDoesNotProduceCautionInsight() {
        let analysis = HRVAnalysis(
            generatedAt: Date(),
            latestMilliseconds: 58,
            baseline28: 55,
            deltaPercent: 4,
            trend: .stable,
            recoveryScore: 72,
            stressScore: 28,
            sampleCount: 10,
            dayCount: 10
        )

        let insights = AnalyticsEngine.insights(for: analysis, workoutMinutes7: 320)

        XCTAssertFalse(insights.contains { $0.title == "運動負荷と回復不足が重なっています" })
    }

    func testMixedMeasurementModesProduceCautionInsight() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: reference)!
        let morningYesterday = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: yesterday)!
        let afternoonToday = calendar.date(bySettingHour: 15, minute: 0, second: 0, of: reference)!
        let samples = [
            HRVSample(date: morningYesterday, milliseconds: 52),
            HRVSample(date: afternoonToday, milliseconds: 49)
        ]

        let snapshot = AnalyticsEngine.makeSnapshot(samples: samples, referenceDate: reference, calendar: calendar)

        XCTAssertTrue(snapshot.insights.contains { $0.title == "測定時間が混在しています" })
    }



    func testDataQualityBreakdownExplainsCoverageFrequencyAndRecency() {
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let samples = (1...14).map { dayOffset in
            HRVSample(date: reference.addingTimeInterval(-Double(dayOffset) * 86_400), milliseconds: 55)
        }

        let snapshot = AnalyticsEngine.makeSnapshot(samples: samples, referenceDate: reference)

        XCTAssertEqual(snapshot.analysis.dataCoveragePoints ?? 0, 22.5, accuracy: 0.001)
        XCTAssertEqual(snapshot.analysis.dataFrequencyPoints ?? 0, 12.5, accuracy: 0.001)
        XCTAssertEqual(snapshot.analysis.dataRecencyPoints ?? 0, 22, accuracy: 0.001)
        XCTAssertEqual(snapshot.analysis.dataQualityScore ?? 0, 57, accuracy: 0.001)
    }

    func testMorningNotificationKeepsMetricsWithRecordingDateAndStalenessCaution() {
        var analysis = HRVAnalysis(sampleCount: 4, dayCount: 4)
        analysis.recoveryScore = 74
        analysis.latestMilliseconds = 62
        analysis.latestDate = Date(timeIntervalSince1970: 1_700_000_000)
        let snapshot = HRVSnapshot(generatedAt: analysis.latestDate!, analysis: analysis, daily: [])

        let body = NotificationCopy.morningBody(snapshot: snapshot, isDemoData: false)

        XCTAssertTrue(body.contains("回復74"))
        XCTAssertTrue(body.contains("記録"))
        XCTAssertTrue(body.contains("古い場合は参考扱い"))
    }

    func testMorningNotificationExplainsIncompleteBaselineWithoutCrowdingOutRecordDate() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        var analysis = HRVAnalysis(sampleCount: 4, dayCount: 4)
        analysis.recoveryScore = 74
        analysis.latestMilliseconds = 62
        analysis.latestDate = reference
        let daily = [1, 2].compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }.map {
            DailyHRV(date: calendar.startOfDay(for: $0), mean: 55, minimum: 50, maximum: 60, sampleCount: 1)
        }
        let snapshot = HRVSnapshot(generatedAt: reference, analysis: analysis, daily: daily)

        let body = NotificationCopy.morningBody(snapshot: snapshot, isDemoData: false)

        XCTAssertTrue(body.contains("基準作成中2/28日"))
        XCTAssertLessThan(body.range(of: "記録")?.lowerBound ?? body.endIndex, body.range(of: "基準作成中")?.lowerBound ?? body.endIndex)
    }

    func testMorningNotificationOmitsBaselineProgressWhenComplete() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        var analysis = HRVAnalysis(sampleCount: 28, dayCount: 28)
        analysis.recoveryScore = 74
        analysis.latestMilliseconds = 62
        analysis.latestDate = reference
        let daily = (1...28).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }.map {
            DailyHRV(date: calendar.startOfDay(for: $0), mean: 55, minimum: 50, maximum: 60, sampleCount: 1)
        }
        let snapshot = HRVSnapshot(generatedAt: reference, analysis: analysis, daily: daily)

        let body = NotificationCopy.morningBody(snapshot: snapshot, isDemoData: false)

        XCTAssertFalse(body.contains("基準作成中"))
    }

    func testPendingTabCommandIsConsumedOnlyOnce() {
        let suiteName = "HRVTrackerTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("テスト用UserDefaultsを作成できません")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        DeepLinkRouter.requestTab(DeepLinkRouter.insightsTab, defaults: defaults)

        XCTAssertEqual(DeepLinkRouter.consumePendingTab(defaults: defaults), DeepLinkRouter.insightsTab)
        XCTAssertNil(DeepLinkRouter.consumePendingTab(defaults: defaults))
    }

    func testPendingTabCommandRejectsInvalidTabAndConsumesCorruptedValueOnce() {
        let suiteName = "HRVTrackerTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("テスト用UserDefaultsを作成できません")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        DeepLinkRouter.requestTab(99, defaults: defaults)
        XCTAssertNil(DeepLinkRouter.consumePendingTab(defaults: defaults))

        defaults.set(99, forKey: DeepLinkRouter.pendingMainTabSelectionKey)
        defaults.set("corrupted", forKey: DeepLinkRouter.pendingMainTabSelectionTokenKey)
        XCTAssertNil(DeepLinkRouter.consumePendingTab(defaults: defaults))
        XCTAssertEqual(defaults.string(forKey: DeepLinkRouter.handledMainTabSelectionTokenKey), "corrupted")
    }

    func testDeepLinkRouterMapsWidgetHostsToStableTabs() {
        XCTAssertEqual(DeepLinkRouter.tabIndex(forURLHost: "analytics"), 1)
        XCTAssertEqual(DeepLinkRouter.tabIndex(forURLHost: "trends"), 2)
        XCTAssertEqual(DeepLinkRouter.tabIndex(forURLHost: "insights"), 3)
        XCTAssertEqual(DeepLinkRouter.tabIndex(forURLHost: "settings"), 4)
        XCTAssertEqual(DeepLinkRouter.tabIndex(forURLHost: "today"), 0)
        XCTAssertEqual(DeepLinkRouter.tabIndex(forURLHost: nil), 0)
    }

    func testWeeklyComparisonComparesCurrentAndPreviousSevenDayMeans() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        let daily = (0..<14).map { index in
            let date = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -13 + index, to: today)!)
            let value: Double = index < 7 ? 50 : 57
            return DailyHRV(date: date, mean: value, minimum: value, maximum: value, sampleCount: 1, morningMean: value)
        }

        let comparison = AnalyticsEngine.weeklyComparison(daily: daily, endingAt: reference, calendar: calendar)

        XCTAssertEqual(comparison.currentDayCount, 7)
        XCTAssertEqual(comparison.previousDayCount, 7)
        XCTAssertEqual(comparison.currentMean ?? 0, 57, accuracy: 0.001)
        XCTAssertEqual(comparison.previousMean ?? 0, 50, accuracy: 0.001)
        XCTAssertEqual(comparison.deltaPercent ?? 0, 14, accuracy: 0.001)
        XCTAssertTrue(comparison.hasEnoughData)
    }

    func testWeekdayWeekendComparisonSeparatesRecentLifestyleRhythm() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        let daily = (0..<28).map { index in
            let date = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -28 + index, to: today)!)
            let value: Double = calendar.isDateInWeekend(date) ? 60 : 50
            return DailyHRV(date: date, mean: value, minimum: value, maximum: value, sampleCount: 1, morningMean: value)
        }

        let comparison = AnalyticsEngine.weekdayWeekendComparison(daily: daily, endingAt: reference, calendar: calendar)

        XCTAssertEqual(comparison.weekdayDayCount + comparison.weekendDayCount, 28)
        XCTAssertEqual(comparison.weekdayMean ?? 0, 50, accuracy: 0.001)
        XCTAssertEqual(comparison.weekendMean ?? 0, 60, accuracy: 0.001)
        XCTAssertEqual(comparison.deltaPercent ?? 0, 20, accuracy: 0.001)
        XCTAssertTrue(comparison.hasEnoughData)
    }

    func testInsightsSurfaceLargeWeekendRhythmDifference() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        var samples: [HRVSample] = []
        for index in 0..<28 {
            let date = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -28 + index, to: today)!)
            let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date)!
            let value: Double = calendar.isDateInWeekend(date) ? 60 : 50
            samples.append(HRVSample(date: noon, milliseconds: value))
        }

        let snapshot = AnalyticsEngine.makeSnapshot(samples: samples, referenceDate: reference, calendar: calendar)

        XCTAssertTrue(snapshot.insights.contains { $0.title == "週末のHRVは高め" })
    }

    func testBaselineRecordCountExcludesTodayAndDatesOutsideTwentyEightDayWindow() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        let dates = [-40, -29, -28, -1, 0].compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let daily = dates.map { date in
            DailyHRV(date: calendar.startOfDay(for: date), mean: 50, minimum: 50, maximum: 50, sampleCount: 1)
        }

        let count = AnalyticsEngine.baselineRecordCount(daily: daily, endingAt: reference, calendar: calendar)

        XCTAssertEqual(count, 2)
    }

    func testBaselineMaturityUsesActionableStagesAtKeyBoundaries() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        func daily(recordingCompletedDays count: Int) -> [DailyHRV] {
            (1...max(count, 1)).compactMap { offset in
                guard count > 0, let date = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
                return DailyHRV(date: calendar.startOfDay(for: date), mean: 50, minimum: 48, maximum: 52, sampleCount: 1)
            }
        }

        XCTAssertEqual(AnalyticsEngine.baselineMaturity(daily: [], endingAt: reference, calendar: calendar).stage, .starting)
        XCTAssertEqual(AnalyticsEngine.baselineMaturity(daily: daily(recordingCompletedDays: 6), endingAt: reference, calendar: calendar).stage, .firstWeek)
        XCTAssertEqual(AnalyticsEngine.baselineMaturity(daily: daily(recordingCompletedDays: 7), endingAt: reference, calendar: calendar).stage, .earlyComparison)
        XCTAssertEqual(AnalyticsEngine.baselineMaturity(daily: daily(recordingCompletedDays: 14), endingAt: reference, calendar: calendar).stage, .strengthening)
        XCTAssertEqual(AnalyticsEngine.baselineMaturity(daily: daily(recordingCompletedDays: 28), endingAt: reference, calendar: calendar).stage, .established)
    }

    func testBaselineMaturityProgressExcludesTodayAndExplainsRemainingDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        let daily = [0, -1, -2].compactMap { calendar.date(byAdding: .day, value: $0, to: today) }.map {
            DailyHRV(date: calendar.startOfDay(for: $0), mean: 50, minimum: 48, maximum: 52, sampleCount: 1)
        }

        let maturity = AnalyticsEngine.baselineMaturity(daily: daily, endingAt: reference, calendar: calendar)

        XCTAssertEqual(maturity.completedDayCount, 2)
        XCTAssertEqual(maturity.daysRemaining, 26)
        XCTAssertEqual(maturity.countText, "2/28日")
        XCTAssertEqual(maturity.progress, 2.0 / 28.0, accuracy: 0.001)
        XCTAssertFalse(maturity.nextAction.isEmpty)
    }

    func testBaselineMaturityAccountsForRollingWindowWhenRecentGapPreventsCompletion() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        let daily = (-28...(-2)).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }.map {
            DailyHRV(date: calendar.startOfDay(for: $0), mean: 50, minimum: 48, maximum: 52, sampleCount: 1)
        }

        let maturity = AnalyticsEngine.baselineMaturity(daily: daily, endingAt: reference, calendar: calendar)

        XCTAssertEqual(maturity.completedDayCount, 27)
        XCTAssertEqual(maturity.daysRemaining, 28)
        XCTAssertTrue(maturity.detail.contains("最短残り28日"))
    }

    func testBaselineMaturityExplainsWhyTodayDoesNotCountUntilComplete() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        let daily = [DailyHRV(date: today, mean: 50, minimum: 48, maximum: 52, sampleCount: 1)]

        let maturity = AnalyticsEngine.baselineMaturity(daily: daily, endingAt: reference, calendar: calendar)

        XCTAssertEqual(maturity.completedDayCount, 0)
        XCTAssertTrue(maturity.detail.contains("今日の記録"))
        XCTAssertTrue(maturity.detail.contains("完了した日"))
    }

    func testDailyMeanMetricBaselineAveragesDaysRatherThanRawSampleCount() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let twoDaysAgo = calendar.date(byAdding: .day, value: -2, to: today)!
        let series = [
            MetricPoint(date: yesterday, value: 60),
            MetricPoint(date: yesterday.addingTimeInterval(3_600), value: 62),
            MetricPoint(date: twoDaysAgo, value: 50)
        ]

        let baseline = AnalyticsEngine.dailyMeanMetricBaseline(from: series, endingAt: reference, calendar: calendar)

        XCTAssertEqual(baseline ?? 0, 55.5, accuracy: 0.001)

        let baselineBeforeLatestDay = AnalyticsEngine.dailyMeanMetricBaseline(from: series, endingAt: yesterday, calendar: calendar)
        XCTAssertEqual(baselineBeforeLatestDay ?? 0, 50, accuracy: 0.001)
    }

    func testPreviousSleepBaselineExcludesLatestNight() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let nights = [6.0, 7.0, 8.0].enumerated().map { index, hours in
            SleepNight(start: start.addingTimeInterval(Double(index) * 86_400), end: start.addingTimeInterval(Double(index) * 86_400 + 8 * 3_600), hours: hours)
        }

        let baseline = AnalyticsEngine.previousSleepBaseline(sleepNights: nights)

        XCTAssertEqual(baseline ?? 0, 6.5, accuracy: 0.001)
    }

    func testPreviousSleepBaselineKeepsLatestHistoryNightWhenDisplayedSleepIsMissingFromHistory() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let nights = [6.0, 7.0].enumerated().map { index, hours in
            SleepNight(start: start.addingTimeInterval(Double(index) * 86_400), end: start.addingTimeInterval(Double(index) * 86_400 + 8 * 3_600), hours: hours)
        }

        let baseline = AnalyticsEngine.previousSleepBaseline(sleepNights: nights, latestHours: 0.5)

        XCTAssertEqual(baseline ?? 0, 6.5, accuracy: 0.001)
    }

    func testDailyMeanMetricBaselineIgnoresInvalidMetricValues() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let series = [
            MetricPoint(date: yesterday, value: 50),
            MetricPoint(date: yesterday.addingTimeInterval(60), value: .nan),
            MetricPoint(date: yesterday.addingTimeInterval(120), value: -20),
            MetricPoint(date: today, value: 56)
        ]

        let baseline = AnalyticsEngine.dailyMeanMetricBaseline(from: series, endingAt: today, calendar: calendar)

        XCTAssertEqual(baseline ?? 0, 50, accuracy: 0.001)
    }

    func testBedtimeVariabilityHandlesTimesAcrossMidnight() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        func night(hour: Double, offset: Int) -> SleepNight {
            let start = calendar.date(byAdding: .day, value: offset, to: day)!.addingTimeInterval(hour * 3_600)
            return SleepNight(start: start, end: start.addingTimeInterval(7 * 3_600), hours: 7)
        }
        let nights = [night(hour: 23, offset: 0), night(hour: 25, offset: 1), night(hour: 21.5, offset: 2)]

        let variability = AnalyticsEngine.bedtimeVariabilityMinutes(sleepNights: nights, calendar: calendar)

        XCTAssertEqual(variability ?? 0, 86.8, accuracy: 1.0)
    }

    func testSleepDurationVariabilityUsesRecentNights() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let nights = [5.0, 7.0, 9.0].enumerated().map { index, hours in
            SleepNight(start: start.addingTimeInterval(Double(index) * 86_400), end: start.addingTimeInterval(Double(index) * 86_400 + 8 * 3_600), hours: hours)
        }

        let variability = AnalyticsEngine.sleepDurationVariabilityHours(sleepNights: nights)

        XCTAssertEqual(variability ?? 0, 2.0, accuracy: 0.01)
    }

    func testBedtimeVariabilityKeepsTimesAroundSixPmClose() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let nights = [17.0 + 50.0 / 60.0, 18.0, 18.0 + 10.0 / 60.0].enumerated().map { index, hour in
            let start = calendar.date(byAdding: .day, value: index, to: day)!.addingTimeInterval(hour * 3_600)
            return SleepNight(start: start, end: start.addingTimeInterval(7 * 3_600), hours: 7)
        }

        let variability = AnalyticsEngine.bedtimeVariabilityMinutes(sleepNights: nights, calendar: calendar)

        XCTAssertEqual(variability ?? 0, 8.2, accuracy: 1.0)
    }

    func testSleepDurationVariabilityIgnoresInvalidNights() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        func night(_ index: Int, hours: Double) -> SleepNight {
            SleepNight(start: start.addingTimeInterval(Double(index) * 86_400), end: start.addingTimeInterval(Double(index) * 86_400 + 8 * 3_600), hours: hours)
        }
        let nights = [night(0, hours: 6), night(1, hours: 8), night(2, hours: .nan), night(3, hours: -2)]

        let variability = AnalyticsEngine.sleepDurationVariabilityHours(sleepNights: nights)

        XCTAssertNil(variability)
    }

    func testBedtimeVariabilityIsZeroForIdenticalTimes() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let nights = (0..<4).map { index in
            let start = calendar.date(byAdding: .day, value: index, to: day)!.addingTimeInterval(23 * 3_600)
            return SleepNight(start: start, end: start.addingTimeInterval(7 * 3_600), hours: 7)
        }

        let variability = AnalyticsEngine.bedtimeVariabilityMinutes(sleepNights: nights, calendar: calendar)

        XCTAssertEqual(variability ?? -1, 0, accuracy: 0.001)
    }

    func testInsightsSurfaceLargeBedtimeVariability() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let nights = [20.0, 25.5, 22.0].enumerated().map { index, hour in
            let start = calendar.date(byAdding: .day, value: index, to: day)!.addingTimeInterval(hour.truncatingRemainder(dividingBy: 24) * 3_600)
            return SleepNight(start: start, end: start.addingTimeInterval(7 * 3_600), hours: 7)
        }
        let analysis = HRVAnalysis(sampleCount: 4, dayCount: 4)

        let insights = AnalyticsEngine.insights(for: analysis, sleepNights: nights, referenceDate: day, calendar: calendar)

        XCTAssertTrue(insights.contains { $0.title == "就寝時刻がばらついています" })
    }

    func testInsightsDoNotUseStaleSleepRhythmHistory() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let oldDay = calendar.date(byAdding: .day, value: -30, to: reference)!
        let nights = [20.0, 25.5, 22.0].enumerated().map { index, hour in
            let start = calendar.date(byAdding: .day, value: index, to: calendar.startOfDay(for: oldDay))!.addingTimeInterval(hour.truncatingRemainder(dividingBy: 24) * 3_600)
            return SleepNight(start: start, end: start.addingTimeInterval(7 * 3_600), hours: 7)
        }
        let analysis = HRVAnalysis(sampleCount: 4, dayCount: 4)

        let insights = AnalyticsEngine.insights(for: analysis, sleepNights: nights, referenceDate: reference, calendar: calendar)

        XCTAssertFalse(insights.contains { $0.title == "就寝時刻がばらついています" })
    }

    func testMeasurementTimeDistributionUsesComparisonHoursAndIgnoresInvalidSamples() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let day = calendar.date(from: DateComponents(year: 2024, month: 3, day: 2))!
        let samples = [(3, 40.0), (4, 50.0), (10, 60.0), (11, 70.0), (17, 80.0), (18, 90.0), (23, 100.0)].map { hour, value in
            HRVSample(date: calendar.date(byAdding: .hour, value: hour, to: day)!, milliseconds: value)
        } + [HRVSample(date: day, milliseconds: -1)]

        let distribution = AnalyticsEngine.measurementTimeDistribution(samples: samples, calendar: calendar)

        XCTAssertEqual(distribution.map(\.sampleCount), [1, 2, 2, 2])
        XCTAssertEqual(distribution.map(\.title), ["深夜", "午前帯", "日中", "夜"])
        XCTAssertEqual(distribution[1].mean, 55)
        XCTAssertEqual(distribution[1].ratio, 2.0 / 7.0, accuracy: 0.0001)
        XCTAssertTrue(AnalyticsEngine.measurementTimeDistribution(samples: [HRVSample(date: day, milliseconds: 0)], calendar: calendar).isEmpty)
    }

    func testLatestSamplesReturnsNewestValidSamplesWithoutFullHistoryOrderDependency() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.date(from: DateComponents(year: 2024, month: 3, day: 2))!
        let samples = (0...9).map { hour in
            HRVSample(date: calendar.date(byAdding: .hour, value: hour, to: day)!, milliseconds: Double(50 + hour))
        } + [HRVSample(date: calendar.date(byAdding: .hour, value: 20, to: day)!, milliseconds: -1)]

        let latest = AnalyticsEngine.latestSamples(Array(samples.reversed()), count: 3)

        XCTAssertEqual(latest.map(\.milliseconds), [59, 58, 57])
        XCTAssertEqual(latest.count, 3)
        XCTAssertEqual(AnalyticsEngine.latestSamples(samples, count: 0), [])
    }

    func testAmbiguousMeasurementSourceIdentifiersFollowsHistoricalNamesBeforeRenaming() {
        let recordedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let samples = [
            HRVSample(date: recordedAt, milliseconds: 50, sourceName: "Apple Watch", sourceIdentifier: "device.one"),
            HRVSample(date: recordedAt.addingTimeInterval(60), milliseconds: 55, sourceName: "Apple Watch", sourceIdentifier: "device.two"),
            HRVSample(date: recordedAt.addingTimeInterval(120), milliseconds: 60, sourceName: "Renamed Watch", sourceIdentifier: "device.one"),
            HRVSample(date: recordedAt.addingTimeInterval(180), milliseconds: -1, sourceName: "Apple Watch", sourceIdentifier: "device.three")
        ]

        let ambiguousIdentifiers = AnalyticsEngine.ambiguousMeasurementSourceIdentifiers(samples: samples)

        XCTAssertEqual(ambiguousIdentifiers, ["device.one", "device.two"])
    }

    func testMeasurementSourceDistributionGroupsValidSamplesAndSortsByCount() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.date(from: DateComponents(year: 2024, month: 3, day: 2))!
        let samples = [
            HRVSample(date: calendar.date(byAdding: .hour, value: 7, to: day)!, milliseconds: 50, sourceName: "Apple Watch"),
            HRVSample(date: calendar.date(byAdding: .hour, value: 8, to: day)!, milliseconds: 60, sourceName: "Apple Watch"),
            HRVSample(date: calendar.date(byAdding: .hour, value: 9, to: day)!, milliseconds: 70, sourceName: " 三方アプリ "),
            HRVSample(date: calendar.date(byAdding: .hour, value: 10, to: day)!, milliseconds: -1, sourceName: "Apple Watch"),
            HRVSample(date: calendar.date(byAdding: .hour, value: 11, to: day)!, milliseconds: 80, sourceName: " ")
        ]

        let distribution = AnalyticsEngine.measurementSourceDistribution(samples: samples)

        XCTAssertEqual(distribution.map(\.sourceName), ["Apple Watch", "不明な提供元", "三方アプリ"])
        XCTAssertEqual(distribution.map(\.sampleCount), [2, 1, 1])
        XCTAssertEqual(distribution[0].mean, 55)
        XCTAssertEqual(distribution[0].ratio, 0.5, accuracy: 0.0001)
        XCTAssertEqual(distribution[0].latestAt, calendar.date(byAdding: .hour, value: 8, to: day)!)
    }

    func testMeasurementSourceDistributionSeparatesSameDisplayNameBySourceIdentifier() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.date(from: DateComponents(year: 2024, month: 3, day: 2))!
        let samples = [
            HRVSample(date: calendar.date(byAdding: .hour, value: 7, to: day)!, milliseconds: 50, sourceName: "Apple Watch", sourceIdentifier: "device.one"),
            HRVSample(date: calendar.date(byAdding: .hour, value: 8, to: day)!, milliseconds: 60, sourceName: "Apple Watch", sourceIdentifier: "device.two"),
            HRVSample(date: calendar.date(byAdding: .hour, value: 9, to: day)!, milliseconds: 70, sourceName: "Renamed Apple Watch", sourceIdentifier: "device.one")
        ]

        let distribution = AnalyticsEngine.measurementSourceDistribution(samples: samples)

        XCTAssertEqual(distribution.count, 2)
        XCTAssertEqual(distribution.map(\.sampleCount), [2, 1])
        XCTAssertEqual(distribution.map(\.sourceName), ["Renamed Apple Watch", "Apple Watch"])
        XCTAssertEqual(distribution.map(\.sourceIdentifier), ["device.one", "device.two"])
        XCTAssertEqual(distribution[0].mean, 60)
    }

    func testMeasurementSourceDistributionUsesDeterministicNameForSameTimestamp() {
        let recordedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let samples = [
            HRVSample(date: recordedAt, milliseconds: 50, sourceName: "Watch B", sourceIdentifier: "device.one"),
            HRVSample(date: recordedAt, milliseconds: 60, sourceName: "Watch A", sourceIdentifier: "device.one")
        ]

        let forward = AnalyticsEngine.measurementSourceDistribution(samples: samples)
        let reversed = AnalyticsEngine.measurementSourceDistribution(samples: Array(samples.reversed()))

        XCTAssertEqual(forward.first?.sourceName, "Watch A")
        XCTAssertEqual(reversed.first?.sourceName, "Watch A")
    }

    func testMeasurementConsistencyDetectsMixedMorningAndAllDayComparisons() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let yesterday = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -1, to: reference)!)
        let today = calendar.startOfDay(for: reference)
        let daily = [
            DailyHRV(date: yesterday, mean: 48, minimum: 44, maximum: 52, sampleCount: 1),
            DailyHRV(date: today, mean: 51, minimum: 47, maximum: 55, sampleCount: 2, morningMean: 53)
        ]

        let consistency = AnalyticsEngine.measurementConsistency(daily: daily, withinDays: 14, endingAt: reference, calendar: calendar)

        XCTAssertEqual(consistency.recordedDayCount, 2)
        XCTAssertEqual(consistency.morningDayCount, 1)
        XCTAssertTrue(consistency.mixedMeasurementModes)
        XCTAssertEqual(consistency.latestUsesMorningMeasurement, true)
        XCTAssertEqual(consistency.averageSamplesPerRecordedDay ?? 0, 1.5, accuracy: 0.001)
        XCTAssertEqual(consistency.morningCoverage ?? 0, 0.5, accuracy: 0.001)
    }

    func testMeasurementConsistencyStillExplainsLatestModeWhenRecentWindowIsEmpty() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let oldDate = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -20, to: reference)!)
        let daily = [DailyHRV(date: oldDate, mean: 51, minimum: 47, maximum: 55, sampleCount: 2)]

        let consistency = AnalyticsEngine.measurementConsistency(daily: daily, withinDays: 14, endingAt: reference, calendar: calendar)

        XCTAssertEqual(consistency.recordedDayCount, 0)
        XCTAssertEqual(consistency.latestUsesMorningMeasurement, false)
    }

    func testScoreBreakdownExplainsRecoveryScore() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        var samples: [HRVSample] = []
        for offset in stride(from: -30, through: 0, by: 1) {
            let day = calendar.date(byAdding: .day, value: offset, to: reference)!
            let noon = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: day)!
            let value: Double = offset == 0 ? 75 : (offset.isMultiple(of: 2) ? 40 : 70)
            samples.append(HRVSample(date: noon, milliseconds: value))
        }

        let analysis = AnalyticsEngine.analyse(samples: samples, referenceDate: reference, calendar: calendar)

        XCTAssertNotNil(analysis.baselineDeltaPoints)
        XCTAssertNotNil(analysis.zScorePoints)
        XCTAssertNotNil(analysis.trendSlopePoints)
        XCTAssertNotNil(analysis.volatilityPenaltyPoints)
        if let baseline = analysis.baselineDeltaPoints,
           let zScore = analysis.zScorePoints,
           let slope = analysis.trendSlopePoints,
           let volatilityPenalty = analysis.volatilityPenaltyPoints {
            XCTAssertEqual(analysis.recoveryScore, Statistics.clamped(52 + baseline + zScore + slope + volatilityPenalty), accuracy: 0.001)
        }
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
        let sampleValues = SampleData.samples(days: 35)
        let snapshot = AnalyticsEngine.makeSnapshot(samples: sampleValues, sleepHours: 7.5)
        XCTAssertFalse(snapshot.daily.isEmpty)
        XCTAssertEqual(snapshot.samples?.count, sampleValues.count)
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




    func testLatestMetricValueUsesNewestValidPositiveSample() {
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let series = [
            MetricPoint(date: reference, value: 56),
            MetricPoint(date: reference.addingTimeInterval(60), value: .nan),
            MetricPoint(date: reference.addingTimeInterval(120), value: -1),
            MetricPoint(date: reference.addingTimeInterval(30), value: 55)
        ]

        XCTAssertEqual(AnalyticsEngine.latestMetricValue(series), 55)
        XCTAssertNil(AnalyticsEngine.latestMetricValue([]))
    }

    func testLatestSleepHoursUsesOnlyNightsEndingOnWakeDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let wakeReference = calendar.date(from: DateComponents(year: 2024, month: 3, day: 10, hour: 12))!
        let wakeDay = calendar.startOfDay(for: wakeReference)
        let previousDay = calendar.date(byAdding: .day, value: -1, to: wakeDay)!
        let latestEnd = calendar.date(byAdding: .hour, value: 7, to: wakeDay)!
        let nights = [
            SleepNight(start: previousDay.addingTimeInterval(20 * 3_600), end: previousDay.addingTimeInterval(23 * 3_600), hours: 8),
            SleepNight(start: wakeDay.addingTimeInterval(-7.25 * 3_600), end: latestEnd, hours: 7.25),
            SleepNight(start: latestEnd, end: latestEnd, hours: 0)
        ]

        XCTAssertEqual(AnalyticsEngine.latestSleepHours(sleepNights: nights, wakeDayContaining: wakeReference, calendar: calendar), 7.25)
        let nextDayReference = calendar.date(byAdding: .day, value: 1, to: wakeReference)!
        XCTAssertNil(AnalyticsEngine.latestSleepHours(sleepNights: nights, wakeDayContaining: nextDayReference, calendar: calendar))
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



    func testSleepNightsUseAwakeBridgeForInterruptedOvernightSleep() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let midnight = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let preMidnightSleep = SleepInterval(start: midnight.addingTimeInterval(-2 * 3_600), end: midnight.addingTimeInterval(-3_600))
        let postMidnightSleep = SleepInterval(start: midnight.addingTimeInterval(2 * 3_600), end: midnight.addingTimeInterval(7 * 3_600))
        let awakeBridge = SleepInterval(start: preMidnightSleep.end, end: postMidnightSleep.start, isAsleep: false)

        let separatedNights = SleepEpisodeBuilder.nightsByWakeDay(from: [preMidnightSleep, postMidnightSleep], calendar: calendar)
        let bridgedNights = SleepEpisodeBuilder.nightsByWakeDay(from: [preMidnightSleep, awakeBridge, postMidnightSleep], calendar: calendar)

        XCTAssertEqual(separatedNights[midnight]?.count, 1)
        XCTAssertEqual(bridgedNights[midnight]?.count, 2)
        XCTAssertEqual(bridgedNights[midnight]?.first?.start, preMidnightSleep.start)
        XCTAssertTrue(bridgedNights[midnight]?.allSatisfy(\.isAsleep) ?? false)
    }

    func testSleepNightsKeepShortOvernightSleep() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let midnight = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let shortNight = SleepInterval(start: midnight.addingTimeInterval(-2 * 3_600), end: midnight.addingTimeInterval(30 * 60))

        let nights = SleepEpisodeBuilder.nightsByWakeDay(from: [shortNight], calendar: calendar)

        XCTAssertEqual(nights[midnight]?.count, 1)
    }

    func testSleepNightsExcludeLongAfternoonNapFromWakeDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let midnight = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let night = SleepInterval(start: midnight.addingTimeInterval(-3_600), end: midnight.addingTimeInterval(7 * 3_600))
        let afternoonNap = SleepInterval(start: midnight.addingTimeInterval(14 * 3_600), end: midnight.addingTimeInterval(17 * 3_600))

        let nights = SleepEpisodeBuilder.nightsByWakeDay(from: [night, afternoonNap], calendar: calendar)

        XCTAssertEqual(nights[midnight]?.count, 1)
        XCTAssertEqual(nights[midnight]?.first?.end, night.end)
    }

    func testSleepNightsKeepLateMorningWakeAfterMidnightStart() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let midnight = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let lateWakeNight = SleepInterval(start: midnight.addingTimeInterval(3_600), end: midnight.addingTimeInterval(11 * 3_600))

        let nights = SleepEpisodeBuilder.nightsByWakeDay(from: [lateWakeNight], calendar: calendar)

        XCTAssertEqual(nights[midnight]?.count, 1)
    }

    func testSleepNightsExcludeMorningAndEveningNaps() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let midnight = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let morningNap = SleepInterval(start: midnight.addingTimeInterval(8 * 3_600), end: midnight.addingTimeInterval(10 * 3_600))
        let eveningNap = SleepInterval(start: midnight.addingTimeInterval(18 * 3_600), end: midnight.addingTimeInterval(19.5 * 3_600))

        let nights = SleepEpisodeBuilder.nightsByWakeDay(from: [morningNap, eveningNap], calendar: calendar)

        XCTAssertTrue(nights.isEmpty)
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


    func testUnavailableMetricHistoryFallsBackToCachedValues() {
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
        let refreshWithoutMetricSeries = AnalyticsEngine.makeSnapshot(
            samples: samples,
            restingHeartRateSeries: nil,
            sleepNights: nil,
            referenceDate: reference,
            calendar: calendar
        )

        let merged = refreshWithoutMetricSeries.fillingUnavailableMetrics(
            from: cached,
            unavailableMetrics: [.restingHeartRateSeries, .sleepNights]
        )

        XCTAssertEqual(merged.analysis.sampleCount, cached.analysis.sampleCount)
        XCTAssertEqual(merged.analysis.sleepCorrelation, cached.analysis.sleepCorrelation)
        XCTAssertEqual(merged.analysis.restingHeartRateCorrelation, cached.analysis.restingHeartRateCorrelation)
        XCTAssertEqual(merged.sleepNights?.count, cached.sleepNights?.count)
        XCTAssertEqual(merged.restingHeartRateSeries?.count, cached.restingHeartRateSeries?.count)
        XCTAssertEqual(merged.unavailableMetrics?.count, 2)
        XCTAssertTrue(merged.isMetricUnavailable(.restingHeartRateSeries))
        XCTAssertTrue(merged.isMetricUnavailable(.sleepNights))
    }


    func testMergedSnapshotRegeneratesInsightsWithMetricHistoryContext() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: reference)
        let series = (1...5).map { offset in
            MetricPoint(date: calendar.date(byAdding: .day, value: -offset, to: today)!, value: 50)
        } + [MetricPoint(date: today, value: 56)]
        var analysis = HRVAnalysis(sampleCount: 4, dayCount: 4)
        analysis.latestMilliseconds = 40
        analysis.latestDate = today
        analysis.deltaPercent = -10
        analysis.recoveryScore = 40
        let day = DailyHRV(date: today, mean: 40, minimum: 38, maximum: 42, sampleCount: 2)
        let refreshed = HRVSnapshot(
            generatedAt: reference,
            analysis: analysis,
            daily: [day],
            restingHeartRate: 56,
            restingHeartRateSeries: series
        )

        let merged = refreshed.fillingUnavailableMetrics(from: refreshed, unavailableMetrics: [])

        XCTAssertTrue(merged.insights.contains { $0.title == "安静時心拍も高め" })
    }

    func testMergingImportedMeasurementsKeepsLiveSecondaryMetrics() {
        let importedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let refreshedAt = importedAt.addingTimeInterval(86_400)
        let hrvDate = importedAt.addingTimeInterval(-3_600)
        let oldNight = SleepNight(start: importedAt.addingTimeInterval(-28_800), end: importedAt.addingTimeInterval(-3_600), hours: 5)
        let newNight = SleepNight(start: refreshedAt.addingTimeInterval(-28_800), end: refreshedAt.addingTimeInterval(-3_600), hours: 8)
        var imported = AnalyticsEngine.makeSnapshot(
            samples: [HRVSample(date: hrvDate, milliseconds: 61)],
            sleepHours: 5,
            sleepNights: [oldNight],
            referenceDate: importedAt
        )
        imported.healthExportImportedAt = importedAt
        let refreshed = AnalyticsEngine.makeSnapshot(
            samples: [],
            sleepHours: 8,
            sleepNights: [newNight],
            referenceDate: refreshedAt
        )

        let merged = refreshed.mergingImportedMeasurements(with: imported, referenceDate: refreshedAt)

        XCTAssertEqual(merged.analysis.sampleCount, imported.analysis.sampleCount)
        XCTAssertEqual(merged.daily.count, imported.daily.count)
        XCTAssertEqual(merged.samples?.map(\.milliseconds), [61])
        XCTAssertEqual(merged.sleepHours, 8)
        XCTAssertEqual(merged.sleepNights?.map(\.hours), [5, 8])
        XCTAssertEqual(merged.healthExportImportedAt, importedAt)
        XCTAssertEqual(merged.generatedAt, refreshedAt)
    }

    func testMergingImportedMeasurementsPreservesImportedSeriesWhenLiveRefreshIsEmpty() {
        let importedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let refreshedAt = importedAt.addingTimeInterval(3_600)
        let night = SleepNight(start: importedAt.addingTimeInterval(-28_800), end: importedAt.addingTimeInterval(-1_800), hours: 7)
        let resting = MetricPoint(date: importedAt.addingTimeInterval(-2_000), value: 55)
        var imported = AnalyticsEngine.makeSnapshot(
            samples: [HRVSample(date: importedAt.addingTimeInterval(-1_000), milliseconds: 61)],
            restingHeartRate: 55,
            sleepHours: 7,
            restingHeartRateSeries: [resting],
            sleepNights: [night],
            referenceDate: importedAt
        )
        imported.healthExportImportedAt = importedAt
        let refreshed = AnalyticsEngine.makeSnapshot(
            samples: [],
            restingHeartRateSeries: [],
            sleepNights: [],
            referenceDate: refreshedAt
        )

        let merged = refreshed.mergingImportedMeasurements(with: imported, referenceDate: refreshedAt)

        XCTAssertEqual(merged.analysis.sampleCount, 1)
        XCTAssertEqual(merged.restingHeartRateSeries?.count, 1)
        XCTAssertEqual(merged.restingHeartRate, 55)
        XCTAssertEqual(merged.sleepNights?.count, 1)
        XCTAssertEqual(merged.healthExportImportedAt, importedAt)
    }

    func testMergingImportedSleepKeepsOneRecordPerWakeDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let wakeDay = calendar.startOfDay(for: reference)
        let liveNight = SleepNight(start: wakeDay.addingTimeInterval(-28_800), end: wakeDay.addingTimeInterval(7 * 3_600), hours: 8)
        let importedNight = SleepNight(start: wakeDay.addingTimeInterval(-28_800), end: wakeDay.addingTimeInterval(23_400), hours: 5)
        let sample = HRVSample(date: reference.addingTimeInterval(-3_600), milliseconds: 61)
        let live = AnalyticsEngine.makeSnapshot(samples: [], sleepNights: [liveNight], referenceDate: reference, calendar: calendar)
        var imported = AnalyticsEngine.makeSnapshot(samples: [sample], sleepNights: [importedNight], referenceDate: reference, calendar: calendar)
        imported.healthExportImportedAt = reference

        let merged = live.mergingImportedMeasurements(with: imported, referenceDate: reference, calendar: calendar)

        XCTAssertEqual(merged.sleepNights?.count, 1)
        XCTAssertEqual(merged.sleepNights?.first?.hours, 8)
    }

    func testMergingImportedMeasurementsDeduplicatesFractionalSecondsAndHandlesHugeMetricValues() {
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let recordedAt = reference.addingTimeInterval(-3_600)
        let liveSample = HRVSample(date: recordedAt.addingTimeInterval(0.6), milliseconds: 61, sourceName: "Apple Watch", sourceIdentifier: "healthkit-source")
        let importedSample = HRVSample(date: recordedAt, milliseconds: 61, sourceName: "Apple Watch")
        let liveMetric = MetricPoint(date: recordedAt.addingTimeInterval(0.6), value: Double.greatestFiniteMagnitude)
        let importedMetric = MetricPoint(date: recordedAt, value: Double.greatestFiniteMagnitude)
        let live = AnalyticsEngine.makeSnapshot(
            samples: [liveSample],
            restingHeartRateSeries: [liveMetric],
            referenceDate: reference
        )
        var imported = AnalyticsEngine.makeSnapshot(
            samples: [importedSample],
            restingHeartRateSeries: [importedMetric],
            referenceDate: reference
        )
        imported.healthExportImportedAt = reference

        let merged = live.mergingImportedMeasurements(with: imported, referenceDate: reference)

        XCTAssertEqual(merged.samples?.count, 1)
        XCTAssertEqual(merged.samples?.first?.sourceIdentifier, "healthkit-source")
        XCTAssertEqual(merged.restingHeartRateSeries?.count, 1)
    }

    func testMergingImportedMeasurementsDeduplicatesInterleavedMetricValuesAtSameTime() {
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let recordedAt = reference.addingTimeInterval(-3_600)
        let live = AnalyticsEngine.makeSnapshot(
            samples: [],
            restingHeartRateSeries: [
                MetricPoint(date: recordedAt, value: 60),
                MetricPoint(date: recordedAt, value: 62)
            ],
            referenceDate: reference
        )
        var imported = AnalyticsEngine.makeSnapshot(
            samples: [HRVSample(date: recordedAt, milliseconds: 61)],
            restingHeartRateSeries: [
                MetricPoint(date: recordedAt, value: 62),
                MetricPoint(date: recordedAt, value: 60)
            ],
            referenceDate: reference
        )
        imported.healthExportImportedAt = reference

        let merged = live.mergingImportedMeasurements(with: imported, referenceDate: reference)

        XCTAssertEqual(merged.restingHeartRateSeries?.count, 2)
    }

    func testMergingImportedMeasurementsKeepsDistinctSourcesWithSameDisplayName() {
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let recordedAt = reference.addingTimeInterval(-3_600)
        let live = AnalyticsEngine.makeSnapshot(
            samples: [
                HRVSample(date: recordedAt.addingTimeInterval(0.6), milliseconds: 61, sourceName: "Watch", sourceIdentifier: "source-a"),
                HRVSample(date: recordedAt.addingTimeInterval(0.6), milliseconds: 61, sourceName: "Watch", sourceIdentifier: "source-b")
            ],
            referenceDate: reference
        )
        var imported = AnalyticsEngine.makeSnapshot(
            samples: [HRVSample(date: recordedAt, milliseconds: 61, sourceName: "Watch")],
            referenceDate: reference
        )
        imported.healthExportImportedAt = reference

        let merged = live.mergingImportedMeasurements(with: imported, referenceDate: reference)

        XCTAssertEqual(merged.samples?.count, 2)
        XCTAssertEqual(Set(merged.samples?.compactMap(\.sourceIdentifier) ?? []), ["source-a", "source-b"])
    }

    func testSuccessfulEmptyRefreshClearsCachedHRVAndMetrics() {
        let cached = SampleData.snapshot
        let emptyRefresh = AnalyticsEngine.makeSnapshot(samples: [], restingHeartRateSeries: [], sleepNights: [])

        let merged = emptyRefresh.fillingUnavailableMetrics(from: cached, unavailableMetrics: [])

        XCTAssertEqual(merged.analysis.sampleCount, 0)
        XCTAssertNil(merged.sleepHours)
        XCTAssertTrue(merged.sleepNights?.isEmpty ?? false)
        XCTAssertTrue(merged.restingHeartRateSeries?.isEmpty ?? false)
        XCTAssertNil(merged.analysis.sleepCorrelation)
        XCTAssertNil(merged.analysis.restingHeartRateCorrelation)
        XCTAssertEqual(merged.unavailableMetrics, [])
    }




    func testFallbackRefreshPreservesWorkoutLoadInsight() {
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        var snapshot = SampleData.snapshot
        snapshot.generatedAt = reference
        snapshot.analysis.generatedAt = reference
        snapshot.analysis.latestDate = reference
        snapshot.analysis.recoveryScore = 42
        snapshot.workoutMinutes7 = 320

        let merged = snapshot.fillingUnavailableMetrics(from: snapshot, unavailableMetrics: [.sleepHours])

        XCTAssertTrue(merged.insights.contains { $0.title == "運動負荷と回復不足が重なっています" })
    }

    func testWidgetContentComparisonIgnoresNonWidgetAuxiliaryDetails() {
        let original = SampleData.snapshot
        var regenerated = original
        regenerated.generatedAt = original.generatedAt.addingTimeInterval(3_600)
        regenerated.analysis.generatedAt = regenerated.generatedAt
        regenerated.respiratoryRate = 15.2
        regenerated.respiratoryRateRecordedAt = original.generatedAt
        regenerated.mindfulMinutes = 20
        regenerated.restingHeartRateSeries = []
        regenerated.sleepNights = []
        regenerated.samples = []

        XCTAssertTrue(regenerated.hasSameWidgetContent(as: original))

        regenerated.sleepHours = (original.sleepHours ?? 7) + 0.5
        XCTAssertFalse(regenerated.hasSameWidgetContent(as: original))
    }

    func testMergedSnapshotRestoresRespiratoryRateRecordDateWhenFetchFails() {
        let recordDate = Date(timeIntervalSince1970: 1_700_000_000)
        let cached = HRVSnapshot(
            analysis: HRVAnalysis(sampleCount: 1, dayCount: 1),
            daily: [],
            respiratoryRate: 13.5,
            respiratoryRateRecordedAt: recordDate
        )
        let refreshed = HRVSnapshot(analysis: HRVAnalysis(sampleCount: 1, dayCount: 1), daily: [])

        let merged = refreshed.fillingUnavailableMetrics(from: cached, unavailableMetrics: [.respiratoryRate])

        XCTAssertEqual(merged.respiratoryRate, 13.5)
        XCTAssertEqual(merged.respiratoryRateRecordedAt, recordDate)
    }

    func testSnapshotDisplayContentComparisonIgnoresRefreshTimestampsAndInsightIDs() {
        let original = SampleData.snapshot
        var regenerated = original
        regenerated.generatedAt = original.generatedAt.addingTimeInterval(3_600)
        regenerated.analysis.generatedAt = regenerated.generatedAt
        regenerated.insights = original.insights.map {
            Insight(title: $0.title, message: $0.message, severity: $0.severity, systemImage: $0.systemImage)
        }

        XCTAssertTrue(regenerated.hasSameDisplayContent(as: original))

        regenerated.analysis.recoveryScore += 1
        XCTAssertFalse(regenerated.hasSameDisplayContent(as: original))
    }

    func testSnapshotStoreRoundTripsAndClearsSnapshot() {
        let suiteName = "HRVTrackerTests.\(UUID().uuidString)"
        let store = SnapshotStore(suiteName: suiteName)

        store.save(SampleData.snapshot)
        XCTAssertEqual(store.load()?.analysis.sampleCount, SampleData.snapshot.analysis.sampleCount)
        XCTAssertNotNil(store.storedGeneratedAt())

        store.clear()
        XCTAssertNil(store.load())
        XCTAssertNil(store.storedGeneratedAt())
        UserDefaults().removePersistentDomain(forName: suiteName)
    }


    func testSnapshotStoreKeepsMeasurementSamplesOutOfDisplaySnapshot() throws {
        let suiteName = "HRVTrackerTests.\(UUID().uuidString)"
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: directory)
            UserDefaults().removePersistentDomain(forName: suiteName)
        }
        let store = SnapshotStore(suiteName: suiteName, storageDirectory: directory)

        store.save(SampleData.snapshot)

        XCTAssertEqual(store.load()?.samples?.count, SampleData.snapshot.samples?.count)
        XCTAssertNil(store.loadDisplaySnapshot()?.samples)
        XCTAssertEqual(store.loadDisplaySnapshot()?.daily.count, store.load()?.daily.count)
        XCTAssertTrue(FileManager.default.fileExists(atPath: directory.appendingPathComponent(HRVConstants.displaySnapshotFilename).path))
    }

    func testDisplaySnapshotIsIgnoredWhenFullSnapshotWasClearedDuringSaveRace() throws {
        let suiteName = "HRVTrackerTests.\(UUID().uuidString)"
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: directory)
            UserDefaults().removePersistentDomain(forName: suiteName)
        }
        let store = SnapshotStore(suiteName: suiteName, storageDirectory: directory)
        store.save(SampleData.snapshot)
        try FileManager.default.removeItem(at: directory.appendingPathComponent(HRVConstants.snapshotFilename))

        XCTAssertNil(store.loadDisplaySnapshot())
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent(HRVConstants.displaySnapshotFilename).path))
    }

    func testDisplaySnapshotFallsBackToFullSnapshotWhenLightweightCopyIsStale() throws {
        let suiteName = "HRVTrackerTests.\(UUID().uuidString)"
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: directory)
            UserDefaults().removePersistentDomain(forName: suiteName)
        }
        let store = SnapshotStore(suiteName: suiteName, storageDirectory: directory)
        let older = AnalyticsEngine.makeSnapshot(samples: [], referenceDate: Date(timeIntervalSince1970: 1_000))
        let newer = AnalyticsEngine.makeSnapshot(samples: [HRVSample(date: Date(timeIntervalSince1970: 1_900), milliseconds: 52)], referenceDate: Date(timeIntervalSince1970: 2_000))
        store.save(older)
        store.save(newer)
        try JSONEncoder.hrvEncoder.encode(older).write(to: directory.appendingPathComponent(HRVConstants.displaySnapshotFilename))

        let loaded = store.loadDisplaySnapshot()

        XCTAssertEqual(loaded?.generatedAt.timeIntervalSince1970 ?? 0, 2_000, accuracy: 0.001)
        XCTAssertEqual(loaded?.samples?.count, 1)
    }

    func testSnapshotStoreRemovesUndecodableSnapshotFile() throws {
        let suiteName = "HRVTrackerTests.\(UUID().uuidString)"
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: directory)
            UserDefaults().removePersistentDomain(forName: suiteName)
        }
        let snapshotURL = directory.appendingPathComponent(HRVConstants.snapshotFilename)
        try Data("corrupted".utf8).write(to: snapshotURL)
        let store = SnapshotStore(suiteName: suiteName, storageDirectory: directory)

        XCTAssertNil(store.load())
        XCTAssertFalse(FileManager.default.fileExists(atPath: snapshotURL.path))
    }

    func testSnapshotStorePrefersNewerDefaultsCopyOverStaleFile() throws {
        let suiteName = "HRVTrackerTests.\(UUID().uuidString)"
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: directory)
            UserDefaults().removePersistentDomain(forName: suiteName)
        }
        let store = SnapshotStore(suiteName: suiteName, storageDirectory: directory)
        let oldSnapshot = AnalyticsEngine.makeSnapshot(samples: [], referenceDate: Date(timeIntervalSince1970: 1_000))
        let newSnapshot = AnalyticsEngine.makeSnapshot(
            samples: [HRVSample(date: Date(timeIntervalSince1970: 900), milliseconds: 52)],
            referenceDate: Date(timeIntervalSince1970: 2_000)
        )
        let oldData = try JSONEncoder.hrvEncoder.encode(oldSnapshot)
        let newData = try JSONEncoder.hrvEncoder.encode(newSnapshot)
        try oldData.write(to: directory.appendingPathComponent(HRVConstants.snapshotFilename))
        UserDefaults(suiteName: suiteName)?.set(newData, forKey: "HRVSnapshot.v1")

        XCTAssertEqual(store.load()?.analysis.sampleCount, 1)
        XCTAssertNil(UserDefaults(suiteName: suiteName)?.data(forKey: "HRVSnapshot.v1"))
    }




    func testSnapshotStoresAggregationTimeZone() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!

        let snapshot = AnalyticsEngine.makeSnapshot(samples: [], calendar: calendar)

        XCTAssertEqual(snapshot.aggregationTimeZoneIdentifier, "Asia/Tokyo")
    }

    func testCSVAndReportUseSnapshotAggregationTimeZoneAfterTravel() {
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let dayStart = tokyo.date(from: DateComponents(year: 2024, month: 3, day: 2))!
        let snapshot = HRVSnapshot(
            analysis: HRVAnalysis(),
            daily: [DailyHRV(date: dayStart, mean: 55, minimum: 48, maximum: 62, sampleCount: 3)],
            aggregationTimeZoneIdentifier: "Asia/Tokyo"
        )

        let csv = HRVExport.csv(snapshot: snapshot, timeZone: TimeZone(identifier: "America/Los_Angeles")!)
        let report = HRVExport.analysisMarkdown(snapshot: snapshot)

        XCTAssertTrue(csv.contains("2024-03-02,"))
        XCTAssertTrue(csv.contains("Asia/Tokyo"))
        XCTAssertFalse(csv.contains("America/Los_Angeles"))
        XCTAssertTrue(report.contains("タイムゾーン: Asia/Tokyo"))
    }

    func testCSVExportPreservesAggregationDayAcrossTimeZoneChange() {
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let tokyoDayStart = tokyo.date(from: DateComponents(year: 2024, month: 3, day: 2))!
        let sample = HRVSample(date: tokyoDayStart.addingTimeInterval(12 * 3_600), milliseconds: 55)
        guard let aggregate = AnalyticsEngine.dailyAggregates(from: [sample], calendar: tokyo).first else {
            XCTFail("Expected aggregate")
            return
        }
        let snapshot = HRVSnapshot(analysis: HRVAnalysis(), daily: [aggregate])

        let csv = HRVExport.csv(snapshot: snapshot, timeZone: TimeZone(identifier: "America/Los_Angeles")!)

        XCTAssertTrue(csv.contains("2024-03-02,"))
    }

    func testCSVExportUsesCalendarDateAndMachineStableDecimals() {
        var calendar = Calendar(identifier: .gregorian)
        let timeZone = TimeZone(identifier: "Asia/Tokyo")!
        calendar.timeZone = timeZone
        let dayStart = calendar.date(from: DateComponents(year: 2024, month: 3, day: 2))!
        let snapshot = HRVSnapshot(
            analysis: HRVAnalysis(),
            daily: [DailyHRV(date: dayStart, mean: 55.234, minimum: 48.1, maximum: 62, sampleCount: 3, morningMean: 57.891)]
        )

        let csv = HRVExport.csv(snapshot: snapshot, timeZone: timeZone)

        XCTAssertTrue(csv.contains("date,mean_ms,min_ms,max_ms,sample_count,morning_mean_ms,measurement_mode,data_mode,timezone,generated_at_utc"))
        XCTAssertTrue(csv.contains("2024-03-02,55.23,48.10,62.00,3,57.89,morning,measured,Asia/Tokyo"))
        XCTAssertTrue(csv.hasSuffix("\n"))
    }

    func testMeasurementCSVExportsIndividualSamplesWithStableTimezoneAndEscaping() {
        var calendar = Calendar(identifier: .gregorian)
        let timeZone = TimeZone(identifier: "Asia/Tokyo")!
        calendar.timeZone = timeZone
        let recordedAt = calendar.date(from: DateComponents(year: 2024, month: 3, day: 2, hour: 15, minute: 4, second: 5))!.addingTimeInterval(0.123)
        let snapshot = HRVSnapshot(
            analysis: HRVAnalysis(),
            daily: [],
            samples: [
                HRVSample(date: recordedAt, milliseconds: 55.234, sourceName: "Apple Watch, Series 9", sourceIdentifier: "com.apple.health.test"),
                HRVSample(date: recordedAt.addingTimeInterval(60), milliseconds: 0, sourceName: "Invalid")
            ],
            aggregationTimeZoneIdentifier: timeZone.identifier
        )

        let csv = HRVExport.measurementsCsv(snapshot: snapshot, timeZone: TimeZone(identifier: "America/Los_Angeles")!)

        XCTAssertTrue(csv.contains("recorded_at_local,recorded_at_utc,day_key,hrv_ms,source,source_identifier,data_mode,timezone"))
        XCTAssertTrue(csv.contains("2024-03-02 15:04:05.123000,2024-03-02T06:04:05.123000Z,2024-03-02,55.23,\"Apple Watch, Series 9\",com.apple.health.test,measured,Asia/Tokyo"))
        XCTAssertFalse(csv.contains("Invalid"))
        XCTAssertTrue(csv.hasSuffix("\n"))
    }

    func testMeasurementCSVNeutralizesFormulaLikeMeasurementSources() {
        let recordedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let snapshot = HRVSnapshot(
            analysis: HRVAnalysis(),
            daily: [],
            samples: [
                HRVSample(date: recordedAt, milliseconds: 55, sourceName: "=HYPERLINK(\"https://example.invalid\")"),
                HRVSample(date: recordedAt, milliseconds: 56, sourceName: "  +cmd")
            ],
            aggregationTimeZoneIdentifier: "Asia/Tokyo"
        )

        let csv = HRVExport.measurementsCsv(snapshot: snapshot)

        XCTAssertTrue(csv.contains("'=HYPERLINK(\"\"https://example.invalid\"\")"))
        XCTAssertTrue(csv.contains("'  +cmd"))
        XCTAssertFalse(csv.contains(",=HYPERLINK"))
    }

    func testMarkdownReportIncludesMeasurementTimeDistribution() {
        let report = HRVExport.analysisMarkdown(snapshot: SampleData.snapshot, isDemoData: true)

        XCTAssertTrue(report.contains("## 測定時間帯の傾向"))
        XCTAssertTrue(report.contains("午前帯（4〜10時）"))
        XCTAssertTrue(report.contains("夜（18〜23時）"))
        XCTAssertTrue(report.contains("## 測定の提供元"))
        XCTAssertTrue(report.contains("Apple Watch:"))
    }

    func testMarkdownReportUsesDateOnlyAggregationRangeAndClearInsufficientPoints() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let firstDay = calendar.date(from: DateComponents(year: 2024, month: 3, day: 2))!
        let secondDay = calendar.date(from: DateComponents(year: 2024, month: 3, day: 3))!
        let snapshot = HRVSnapshot(
            analysis: HRVAnalysis(),
            daily: [
                DailyHRV(date: secondDay, mean: 55, minimum: 50, maximum: 60, sampleCount: 1),
                DailyHRV(date: firstDay, mean: 52, minimum: 48, maximum: 56, sampleCount: 1)
            ]
        )

        let report = HRVExport.analysisMarkdown(snapshot: snapshot)
        let rangeLine = report.split(separator: "\n").first { $0.hasPrefix("- 集計期間:") }

        XCTAssertNotNil(rangeLine)
        XCTAssertFalse(rangeLine?.contains("0:00") ?? true)
        XCTAssertTrue(report.contains("不足（45点満点）"))
    }

    func testMarkdownReportExplainsDemoDataAndCoverage() {
        let snapshot = HRVSnapshot(
            analysis: HRVAnalysis(sampleCount: 4, dayCount: 2),
            daily: [],
            sleepHours: 7.25
        )

        let report = HRVExport.analysisMarkdown(snapshot: snapshot, isDemoData: true)

        XCTAssertTrue(report.contains("デモデータ"))
        XCTAssertTrue(report.contains("記録日数: 2日"))
        XCTAssertTrue(report.contains("HRVサンプル数: 4件"))
        XCTAssertTrue(report.contains("昨夜の睡眠: 7.3 時間") || report.contains("昨夜の睡眠: 7.2 時間"))
    }




    func testMergingSnapshotsPreservesMixedMeasurementModeInsight() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let yesterday = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -1, to: reference)!)
        let today = calendar.startOfDay(for: reference)
        let daily = [
            DailyHRV(date: yesterday, mean: 48, minimum: 44, maximum: 52, sampleCount: 1),
            DailyHRV(date: today, mean: 51, minimum: 47, maximum: 55, sampleCount: 1, morningMean: 53)
        ]
        let refreshed = HRVSnapshot(generatedAt: reference, analysis: HRVAnalysis(sampleCount: 2, dayCount: 2), daily: daily)

        let merged = refreshed.fillingUnavailableMetrics(from: refreshed, unavailableMetrics: [])

        XCTAssertTrue(merged.insights.contains { $0.title == "測定時間が混在しています" })
    }


    func testMarkdownReportDoesNotClaimZeroShortNightsWithoutSleepHistory() {
        let snapshot = AnalyticsEngine.makeSnapshot(samples: [], referenceDate: Date(timeIntervalSince1970: 1_700_000_000))

        let report = HRVExport.analysisMarkdown(snapshot: snapshot)

        XCTAssertTrue(report.contains("6時間未満の夜: —"))
        XCTAssertFalse(report.contains("6時間未満の夜: 0夜"))
    }

    func testMarkdownReportIncludesScoreBreakdownAndMeasurementContext() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let snapshot = HRVSnapshot(
            generatedAt: Date(),
            analysis: HRVAnalysis(
                sampleCount: 3,
                dayCount: 2,
                baselineDeltaPoints: 2.5,
                zScorePoints: 1.2,
                trendSlopePoints: -0.8,
                volatilityPenaltyPoints: -3.0
            ),
            daily: [
                DailyHRV(date: yesterday, mean: 48, minimum: 44, maximum: 52, sampleCount: 1),
                DailyHRV(date: today, mean: 51, minimum: 47, maximum: 55, sampleCount: 2, morningMean: 53)
            ],
            respiratoryRate: 13.8,
            respiratoryRateRecordedAt: today,
            restingHeartRateSeries: [MetricPoint(date: today, value: 55)],
            sleepNights: [SleepNight(start: yesterday, end: today, hours: 7.2)]
        )

        let report = HRVExport.analysisMarkdown(snapshot: snapshot)

        XCTAssertTrue(report.contains("## 回復スコアの内訳"))
        XCTAssertTrue(report.contains("ベースライン差: +2.5点"))
        XCTAssertTrue(report.contains("## 測定条件"))
        XCTAssertTrue(report.contains("## 週次比較"))
        XCTAssertTrue(report.contains("直近7日の範囲: 記録済みの当日を含みます"))
        XCTAssertTrue(report.contains("## 平日/週末リズム"))
        XCTAssertTrue(report.contains("平日/週末の範囲: 未完了の当日は除外します"))
        XCTAssertTrue(report.contains("## データ信頼性の内訳"))
        XCTAssertTrue(report.contains("## ベースライン成熟度"))
        XCTAssertTrue(report.contains("記録済みの比較日数: 1/28日"))
        XCTAssertTrue(report.contains("次にすること:"))
        XCTAssertTrue(report.contains("## 睡眠履歴"))
        XCTAssertTrue(report.contains("## エクスポート情報"))
        XCTAssertTrue(report.contains("午前帯で比較できる日: 1/2日"))
        XCTAssertTrue(report.contains("午前優先と全日平均の混在: あり"))
        XCTAssertTrue(report.contains("相関係数は因果関係を示しません"))
        XCTAssertTrue(report.contains("タイムゾーンに基づきます"))
        XCTAssertTrue(report.contains("睡眠の最新記録:"))
        XCTAssertTrue(report.contains("安静時心拍の最新記録:"))
        XCTAssertTrue(report.contains("呼吸数の最新記録:"))
        XCTAssertTrue(report.contains("途中覚醒やベッドにいた区間は分割睡眠を同じ夜へ結ぶ判断に使い"))
        XCTAssertTrue(report.contains("日中の仮眠は夜間睡眠に含めません"))
    }


    func testMarkdownReportKeepsLatestMeasurementModeOutsideRecentWindow() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let generatedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let oldDay = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -30, to: generatedAt)!)
        let snapshot = HRVSnapshot(
            generatedAt: generatedAt,
            analysis: HRVAnalysis(sampleCount: 1, dayCount: 1),
            daily: [DailyHRV(date: oldDay, mean: 48, minimum: 44, maximum: 52, sampleCount: 1, morningMean: 50)]
        )

        let report = HRVExport.analysisMarkdown(snapshot: snapshot)

        XCTAssertTrue(report.contains("最新値の比較方法: 午前4〜10時優先"))
        XCTAssertTrue(report.contains("午前帯で比較できる日: 0/0日"))
    }

    func testMarkdownReportMarksFallbackMetricValues() {
        let snapshot = HRVSnapshot(
            analysis: HRVAnalysis(sampleCount: 4, dayCount: 2),
            daily: [],
            sleepHours: 6.5,
            unavailableMetrics: [.sleepHours]
        )

        let report = HRVExport.analysisMarkdown(snapshot: snapshot)

        XCTAssertTrue(report.contains("昨夜の睡眠: 6.5 時間（前回値）"))
    }

    func testSnapshotRoundTripsThroughJSON() throws {
        let original = SampleData.snapshot
        let data = try JSONEncoder.hrvEncoder.encode(original)
        let decoded = try JSONDecoder.hrvDecoder.decode(HRVSnapshot.self, from: data)
        XCTAssertEqual(decoded.analysis.sampleCount, original.analysis.sampleCount)
        XCTAssertEqual(decoded.daily.count, original.daily.count)
        XCTAssertEqual(decoded.samples?.count, original.samples?.count)
        XCTAssertEqual(decoded.workoutMinutes7, original.workoutMinutes7)
        XCTAssertEqual(decoded.analysis.dataQualityScore, original.analysis.dataQualityScore)
        XCTAssertEqual(decoded.aggregationTimeZoneIdentifier, original.aggregationTimeZoneIdentifier)
    }

    func testUserFacingFormattingUsesJapaneseUnits() {
        XCTAssertTrue(HRVFormatting.milliseconds(62.4).contains("ミリ秒"))
        XCTAssertFalse(HRVFormatting.milliseconds(62.4).contains("ms"))
        XCTAssertTrue(HRVFormatting.hours(6.5).contains("時間"))
        XCTAssertFalse(HRVFormatting.hours(6.5).contains("h"))
        XCTAssertEqual(HRVFormatting.milliseconds(nil), "—")
        XCTAssertEqual(HRVFormatting.hours(nil), "—")
        XCTAssertTrue(HRVFormatting.percent(3.2).hasPrefix("+"))
    }

    func testMissingDayStatsTreatsTodayAsPendingNotMissing() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = calendar.date(from: DateComponents(year: 2024, month: 3, day: 10, hour: 12))!

        let stats = AnalyticsEngine.missingDayStats(daily: [], withinDays: 3, endingAt: reference, calendar: calendar)

        XCTAssertEqual(stats.missingCount, 2)
        XCTAssertEqual(stats.longestRun, 2)
        XCTAssertTrue(stats.pendingToday)
    }

    func testMissingDayStatsUsesRecordedTodayAndPastGaps() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let reference = calendar.date(from: DateComponents(year: 2024, month: 3, day: 10, hour: 12))!
        let today = calendar.startOfDay(for: reference)
        let twoDaysAgo = calendar.date(byAdding: .day, value: -2, to: today)!
        let daily = [
            DailyHRV(date: twoDaysAgo, mean: 52, minimum: 50, maximum: 54, sampleCount: 1),
            DailyHRV(date: today, mean: 55, minimum: 53, maximum: 57, sampleCount: 1)
        ]

        let stats = AnalyticsEngine.missingDayStats(daily: daily, withinDays: 3, endingAt: reference, calendar: calendar)

        XCTAssertEqual(stats.missingCount, 1)
        XCTAssertEqual(stats.longestRun, 1)
        XCTAssertFalse(stats.pendingToday)
    }

    func testSnapshotMeasurementStalenessUsesSharedThreshold() {
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let freshDate = reference.addingTimeInterval(-HRVSnapshot.measurementStalenessInterval + 60)
        let staleDate = reference.addingTimeInterval(-HRVSnapshot.measurementStalenessInterval - 60)
        let freshSnapshot = HRVSnapshot(analysis: HRVAnalysis(latestDate: freshDate), daily: [])
        let staleSnapshot = HRVSnapshot(analysis: HRVAnalysis(latestDate: staleDate), daily: [])
        let emptySnapshot = HRVSnapshot(analysis: HRVAnalysis(), daily: [])

        XCTAssertFalse(freshSnapshot.isLatestMeasurementStale(at: reference))
        XCTAssertTrue(staleSnapshot.isLatestMeasurementStale(at: reference))
        XCTAssertFalse(emptySnapshot.isLatestMeasurementStale(at: reference))
    }
    func testBackgroundRefreshPlannerUsesRegularIntervalWhenNotificationDisabled() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2024, month: 3, day: 10, hour: 6))!

        let result = BackgroundRefreshPlanner.nextRefreshDate(
            now: now,
            notificationEnabled: false,
            notificationHour: 7,
            notificationMinute: 15,
            calendar: calendar
        )

        XCTAssertEqual(result, now.addingTimeInterval(3 * 3_600))
    }

    func testBackgroundRefreshPlannerRefreshesBeforeMorningNotification() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2024, month: 3, day: 10, hour: 6))!
        let expected = calendar.date(from: DateComponents(year: 2024, month: 3, day: 10, hour: 6, minute: 45))!

        let result = BackgroundRefreshPlanner.nextRefreshDate(
            now: now,
            notificationEnabled: true,
            notificationHour: 7,
            notificationMinute: 15,
            calendar: calendar
        )

        XCTAssertEqual(result, expected)
    }

    func testBackgroundRefreshPlannerDoesNotRepeatInsideNotificationLeadWindow() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2024, month: 3, day: 10, hour: 7))!

        let result = BackgroundRefreshPlanner.nextRefreshDate(
            now: now,
            notificationEnabled: true,
            notificationHour: 7,
            notificationMinute: 15,
            calendar: calendar
        )

        XCTAssertEqual(result, now.addingTimeInterval(3 * 3_600))
    }

    func testBackgroundRefreshPlannerKeepsEarlierRegularRefresh() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2024, month: 3, day: 10, hour: 0))!

        let result = BackgroundRefreshPlanner.nextRefreshDate(
            now: now,
            regularInterval: 60 * 60,
            notificationEnabled: true,
            notificationHour: 7,
            notificationMinute: 15,
            calendar: calendar
        )

        XCTAssertEqual(result, now.addingTimeInterval(60 * 60))
    }

    func testBackgroundRefreshPlannerRejectsInvalidNotificationTime() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2024, month: 3, day: 10, hour: 6))!

        let result = BackgroundRefreshPlanner.nextRefreshDate(
            now: now,
            notificationEnabled: true,
            notificationHour: 24,
            notificationMinute: 15,
            calendar: calendar
        )

        XCTAssertEqual(result, now.addingTimeInterval(3 * 3_600))
    }

}
