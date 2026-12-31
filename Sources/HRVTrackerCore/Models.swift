import Foundation

public enum HRVConstants {
    public static let appGroupIdentifier = "group.com.ka0923s.hrvtracker"
    public static let snapshotFilename = "hrv-snapshot.json"
    public static let displaySnapshotFilename = "hrv-display-snapshot.json"
    public static let backgroundRefreshIdentifier = "com.ka0923s.hrvtracker.refresh"
}

public struct HRVSample: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var milliseconds: Double
    public var sourceName: String
    public var sourceIdentifier: String?

    public init(id: UUID = UUID(), date: Date, milliseconds: Double, sourceName: String = "Apple Watch", sourceIdentifier: String? = nil) {
        self.id = id
        self.date = date
        self.milliseconds = milliseconds
        self.sourceName = sourceName
        self.sourceIdentifier = sourceIdentifier
    }
}

public struct MetricPoint: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var value: Double

    public init(id: UUID = UUID(), date: Date, value: Double) {
        self.id = id
        self.date = date
        self.value = value
    }
}

public struct SleepNight: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var start: Date
    public var end: Date
    public var hours: Double

    public init(id: UUID = UUID(), start: Date, end: Date, hours: Double) {
        self.id = id
        self.start = start
        self.end = end
        self.hours = hours
    }
}

public struct DailyHRV: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var dayKey: String?
    public var mean: Double
    public var minimum: Double
    public var maximum: Double
    public var sampleCount: Int
    public var morningMean: Double?

    public var preferredMean: Double {
        morningMean ?? mean
    }

    public init(id: UUID = UUID(), date: Date, dayKey: String? = nil, mean: Double, minimum: Double, maximum: Double, sampleCount: Int, morningMean: Double? = nil) {
        self.id = id
        self.date = date
        self.dayKey = dayKey
        self.mean = mean
        self.minimum = minimum
        self.maximum = maximum
        self.sampleCount = sampleCount
        self.morningMean = morningMean
    }
}


public struct WeeklyHRVComparison: Codable, Hashable, Sendable {
    public var currentMean: Double?
    public var previousMean: Double?
    public var deltaPercent: Double?
    public var currentDayCount: Int
    public var previousDayCount: Int

    public init(currentMean: Double?, previousMean: Double?, deltaPercent: Double?, currentDayCount: Int, previousDayCount: Int) {
        self.currentMean = currentMean
        self.previousMean = previousMean
        self.deltaPercent = deltaPercent
        self.currentDayCount = currentDayCount
        self.previousDayCount = previousDayCount
    }

    public var hasEnoughData: Bool {
        currentDayCount >= 4 && previousDayCount >= 4 && deltaPercent != nil
    }
}


public struct WeekdayWeekendHRVComparison: Codable, Hashable, Sendable {
    public var weekdayMean: Double?
    public var weekendMean: Double?
    public var deltaPercent: Double?
    public var weekdayDayCount: Int
    public var weekendDayCount: Int

    public init(weekdayMean: Double?, weekendMean: Double?, deltaPercent: Double?, weekdayDayCount: Int, weekendDayCount: Int) {
        self.weekdayMean = weekdayMean
        self.weekendMean = weekendMean
        self.deltaPercent = deltaPercent
        self.weekdayDayCount = weekdayDayCount
        self.weekendDayCount = weekendDayCount
    }

    public var hasEnoughData: Bool {
        weekdayDayCount >= 3 && weekendDayCount >= 3 && deltaPercent != nil
    }
}

public struct MeasurementConsistency: Codable, Hashable, Sendable {
    public var recordedDayCount: Int
    public var morningDayCount: Int
    public var mixedMeasurementModes: Bool
    public var latestUsesMorningMeasurement: Bool?
    public var averageSamplesPerRecordedDay: Double?

    public init(recordedDayCount: Int, morningDayCount: Int, mixedMeasurementModes: Bool, latestUsesMorningMeasurement: Bool?, averageSamplesPerRecordedDay: Double?) {
        self.recordedDayCount = recordedDayCount
        self.morningDayCount = morningDayCount
        self.mixedMeasurementModes = mixedMeasurementModes
        self.latestUsesMorningMeasurement = latestUsesMorningMeasurement
        self.averageSamplesPerRecordedDay = averageSamplesPerRecordedDay
    }

    public var morningCoverage: Double? {
        guard recordedDayCount > 0 else { return nil }
        return Double(morningDayCount) / Double(recordedDayCount)
    }
}

public struct MeasurementTimeBucket: Codable, Hashable, Identifiable, Sendable {
    public var title: String
    public var rangeDescription: String
    public var startHour: Int
    public var endHour: Int
    public var sampleCount: Int
    public var ratio: Double
    public var mean: Double?

    public init(title: String, rangeDescription: String, startHour: Int, endHour: Int, sampleCount: Int, ratio: Double, mean: Double?) {
        self.title = title
        self.rangeDescription = rangeDescription
        self.startHour = startHour
        self.endHour = endHour
        self.sampleCount = sampleCount
        self.ratio = ratio
        self.mean = mean
    }

    public var id: String { title }
}

public struct MeasurementSourceSummary: Codable, Hashable, Identifiable, Sendable {
    public var sourceName: String
    public var sourceIdentifier: String?
    public var sampleCount: Int
    public var ratio: Double
    public var mean: Double?
    public var latestAt: Date

    public init(sourceName: String, sourceIdentifier: String? = nil, sampleCount: Int, ratio: Double, mean: Double?, latestAt: Date) {
        self.sourceName = sourceName
        self.sourceIdentifier = sourceIdentifier
        self.sampleCount = sampleCount
        self.ratio = ratio
        self.mean = mean
        self.latestAt = latestAt
    }

    public var id: String { sourceIdentifier ?? sourceName }
}

public enum TrendDirection: String, Codable, Sendable {
    case rising
    case stable
    case falling
    case insufficient

    public var displayName: String {
        switch self {
        case .rising: return "上向き"
        case .stable: return "安定"
        case .falling: return "下向き"
        case .insufficient: return "判定中"
        }
    }
}

public struct TrendAssessment: Codable, Hashable, Sendable {
    public var direction: TrendDirection
    public var slopePerDay: Double?

    public init(direction: TrendDirection, slopePerDay: Double?) {
        self.direction = direction
        self.slopePerDay = slopePerDay
    }
}

public struct MissingDayStats: Codable, Hashable, Sendable {
    public var missingCount: Int
    public var longestRun: Int
    public var pendingToday: Bool

    public init(missingCount: Int, longestRun: Int, pendingToday: Bool) {
        self.missingCount = missingCount
        self.longestRun = longestRun
        self.pendingToday = pendingToday
    }
}

public enum RecoveryBand: String, Codable, Sendable {
    case prime
    case ready
    case balanced
    case strained
    case recover

    public init(score: Double) {
        if score >= 85 {
            self = .prime
        } else if score >= 70 {
            self = .ready
        } else if score >= 50 {
            self = .balanced
        } else if score >= 35 {
            self = .strained
        } else {
            self = .recover
        }
    }

    public var displayName: String {
        switch self {
        case .prime: return "最高の状態"
        case .ready: return "準備OK"
        case .balanced: return "バランス"
        case .strained: return "負荷高め"
        case .recover: return "回復優先"
        }
    }

    public var guidance: String {
        switch self {
        case .prime: return "高強度のトレーニングや集中作業に取り組める可能性がある目安です。体感も確認しましょう。"
        case .ready: return "通常どおり活動できる目安です。質の高い睡眠を維持しましょう。"
        case .balanced: return "無理はせず、日中に短い休息を挟むのがおすすめです。"
        case .strained: return "強度を落とし、呼吸・水分・睡眠を優先してください。"
        case .recover: return "回復を優先する日にしましょう。症状がある場合は医療機関に相談してください。"
        }
    }
}

public struct HRVAnalysis: Codable, Hashable, Sendable {
    public var generatedAt: Date
    public var latestMilliseconds: Double?
    public var latestDate: Date?
    public var baseline7: Double?
    public var baseline28: Double?
    public var baseline90: Double?
    public var deltaPercent: Double?
    public var zScore: Double?
    public var volatilityPercent: Double?
    public var slopePerDay: Double?
    public var trend: TrendDirection
    public var recoveryScore: Double
    public var stressScore: Double
    public var recoveryBand: RecoveryBand
    public var sampleCount: Int
    public var dayCount: Int
    public var percentile25: Double?
    public var median: Double?
    public var percentile75: Double?
    public var consistencyPercent: Double?
    public var sleepCorrelation: Double?
    public var restingHeartRateCorrelation: Double?
    public var dataQualityScore: Double?
    public var dataQualityReasons: [String]?
    public var dataCoveragePoints: Double?
    public var dataFrequencyPoints: Double?
    public var dataRecencyPoints: Double?
    public var baselineDeltaPoints: Double?
    public var zScorePoints: Double?
    public var trendSlopePoints: Double?
    public var volatilityPenaltyPoints: Double?

    public init(
        generatedAt: Date = Date(),
        latestMilliseconds: Double? = nil,
        latestDate: Date? = nil,
        baseline7: Double? = nil,
        baseline28: Double? = nil,
        baseline90: Double? = nil,
        deltaPercent: Double? = nil,
        zScore: Double? = nil,
        volatilityPercent: Double? = nil,
        slopePerDay: Double? = nil,
        trend: TrendDirection = .insufficient,
        recoveryScore: Double = 50,
        stressScore: Double = 50,
        recoveryBand: RecoveryBand? = nil,
        sampleCount: Int = 0,
        dayCount: Int = 0,
        percentile25: Double? = nil,
        median: Double? = nil,
        percentile75: Double? = nil,
        consistencyPercent: Double? = nil,
        sleepCorrelation: Double? = nil,
        restingHeartRateCorrelation: Double? = nil,
        dataQualityScore: Double? = nil,
        dataQualityReasons: [String]? = nil,
        dataCoveragePoints: Double? = nil,
        dataFrequencyPoints: Double? = nil,
        dataRecencyPoints: Double? = nil,
        baselineDeltaPoints: Double? = nil,
        zScorePoints: Double? = nil,
        trendSlopePoints: Double? = nil,
        volatilityPenaltyPoints: Double? = nil
    ) {
        self.generatedAt = generatedAt
        self.latestMilliseconds = latestMilliseconds
        self.latestDate = latestDate
        self.baseline7 = baseline7
        self.baseline28 = baseline28
        self.baseline90 = baseline90
        self.deltaPercent = deltaPercent
        self.zScore = zScore
        self.volatilityPercent = volatilityPercent
        self.slopePerDay = slopePerDay
        self.trend = trend
        self.recoveryScore = recoveryScore
        self.stressScore = stressScore
        self.recoveryBand = recoveryBand ?? RecoveryBand(score: recoveryScore)
        self.sampleCount = sampleCount
        self.dayCount = dayCount
        self.percentile25 = percentile25
        self.median = median
        self.percentile75 = percentile75
        self.consistencyPercent = consistencyPercent
        self.sleepCorrelation = sleepCorrelation
        self.restingHeartRateCorrelation = restingHeartRateCorrelation
        self.dataQualityScore = dataQualityScore
        self.dataQualityReasons = dataQualityReasons
        self.dataCoveragePoints = dataCoveragePoints
        self.dataFrequencyPoints = dataFrequencyPoints
        self.dataRecencyPoints = dataRecencyPoints
        self.baselineDeltaPoints = baselineDeltaPoints
        self.zScorePoints = zScorePoints
        self.trendSlopePoints = trendSlopePoints
        self.volatilityPenaltyPoints = volatilityPenaltyPoints
    }

    public var hasData: Bool {
        sampleCount > 0 && dayCount > 0
    }
}

public struct Insight: Codable, Hashable, Identifiable, Sendable {
    public enum Severity: String, Codable, Sendable {
        case positive
        case neutral
        case attention
        case warning
    }

    public var id: UUID
    public var title: String
    public var message: String
    public var severity: Severity
    public var systemImage: String

    public init(id: UUID = UUID(), title: String, message: String, severity: Severity, systemImage: String) {
        self.id = id
        self.title = title
        self.message = message
        self.severity = severity
        self.systemImage = systemImage
    }
}

public enum SnapshotMetricKind: String, Codable, Hashable, Sendable {
    case restingHeartRate
    case respiratoryRate
    case sleepHours
    case mindfulMinutes
    case workoutMinutes
    case restingHeartRateSeries
    case sleepNights

    public var displayName: String {
        switch self {
        case .restingHeartRate: return "安静時心拍"
        case .respiratoryRate: return "呼吸数"
        case .sleepHours: return "睡眠"
        case .mindfulMinutes: return "マインドフルネス"
        case .workoutMinutes: return "運動時間"
        case .restingHeartRateSeries: return "安静時心拍の履歴"
        case .sleepNights: return "睡眠履歴"
        }
    }
}

public final class HRVSnapshotFetchResult: Sendable {
    public let snapshot: HRVSnapshot
    public let unavailableMetrics: Set<SnapshotMetricKind>

    public init(snapshot: HRVSnapshot, unavailableMetrics: Set<SnapshotMetricKind>) {
        self.snapshot = snapshot
        self.unavailableMetrics = unavailableMetrics
    }
}

public struct HRVSnapshot: Codable, Hashable, Sendable {
    public var generatedAt: Date
    public var analysis: HRVAnalysis
    public var daily: [DailyHRV]
    /// Individual HRV measurements retained for detailed export. Widgets must not use this large payload.
    public var samples: [HRVSample]?
    public var restingHeartRate: Double?
    public var respiratoryRate: Double?
    public var respiratoryRateRecordedAt: Date?
    public var sleepHours: Double?
    public var mindfulMinutes: Double?
    public var workoutMinutes7: Double?
    public var restingHeartRateSeries: [MetricPoint]?
    public var sleepNights: [SleepNight]?
    /// Metrics whose latest HealthKit fetch failed. Values shown for them may be cached fallback values.
    public var unavailableMetrics: [SnapshotMetricKind]?
    /// Set when this snapshot was imported from an Apple Health export instead of read live through HealthKit.
    public var healthExportImportedAt: Date?
    /// Time zone used when the HRV samples were grouped into calendar days.
    public var aggregationTimeZoneIdentifier: String?
    public var insights: [Insight]

    public init(
        generatedAt: Date = Date(),
        analysis: HRVAnalysis,
        daily: [DailyHRV],
        samples: [HRVSample]? = nil,
        restingHeartRate: Double? = nil,
        respiratoryRate: Double? = nil,
        respiratoryRateRecordedAt: Date? = nil,
        sleepHours: Double? = nil,
        mindfulMinutes: Double? = nil,
        workoutMinutes7: Double? = nil,
        restingHeartRateSeries: [MetricPoint]? = nil,
        sleepNights: [SleepNight]? = nil,
        unavailableMetrics: [SnapshotMetricKind]? = nil,
        healthExportImportedAt: Date? = nil,
        aggregationTimeZoneIdentifier: String? = nil,
        insights: [Insight] = []
    ) {
        self.generatedAt = generatedAt
        self.analysis = analysis
        self.daily = daily
        self.samples = samples
        self.restingHeartRate = restingHeartRate
        self.respiratoryRate = respiratoryRate
        self.respiratoryRateRecordedAt = respiratoryRateRecordedAt
        self.sleepHours = sleepHours
        self.mindfulMinutes = mindfulMinutes
        self.workoutMinutes7 = workoutMinutes7
        self.restingHeartRateSeries = restingHeartRateSeries
        self.sleepNights = sleepNights
        self.unavailableMetrics = unavailableMetrics
        self.healthExportImportedAt = healthExportImportedAt
        self.aggregationTimeZoneIdentifier = aggregationTimeZoneIdentifier
        self.insights = insights
    }
}

public extension HRVSnapshot {
    static let measurementStalenessInterval: TimeInterval = 36 * 3_600

    var latestMeasurementIsStale: Bool {
        isLatestMeasurementStale(at: Date())
    }

    func isLatestMeasurementStale(at referenceDate: Date) -> Bool {
        guard let date = analysis.latestDate else { return false }
        return referenceDate.timeIntervalSince(date) > Self.measurementStalenessInterval
    }

    func fillingUnavailableMetrics(from cached: HRVSnapshot, unavailableMetrics: Set<SnapshotMetricKind>) -> HRVSnapshot {
        var merged = self
        merged.unavailableMetrics = unavailableMetrics.sorted { $0.rawValue < $1.rawValue }
        if unavailableMetrics.contains(.restingHeartRate) {
            merged.restingHeartRate = cached.restingHeartRate
        }
        if unavailableMetrics.contains(.respiratoryRate) {
            merged.respiratoryRate = cached.respiratoryRate
            merged.respiratoryRateRecordedAt = cached.respiratoryRateRecordedAt
        }
        if unavailableMetrics.contains(.sleepHours) {
            merged.sleepHours = cached.sleepHours
        }
        if unavailableMetrics.contains(.mindfulMinutes) {
            merged.mindfulMinutes = cached.mindfulMinutes
        }
        if unavailableMetrics.contains(.workoutMinutes) {
            merged.workoutMinutes7 = cached.workoutMinutes7
        }
        if unavailableMetrics.contains(.restingHeartRateSeries) {
            merged.restingHeartRateSeries = cached.restingHeartRateSeries
        }
        if unavailableMetrics.contains(.sleepNights) {
            merged.sleepNights = cached.sleepNights
        }
        merged.refreshMetricDerivedContent()
        return merged
    }

    /// Merges a Health export snapshot with this live snapshot as complementary views of the same HealthKit data.
    /// Series-backed metrics are unioned and derived values are recalculated at the live refresh date.
    func mergingImportedMeasurements(with importedSnapshot: HRVSnapshot, referenceDate: Date = Date(), calendar: Calendar = .current) -> HRVSnapshot {
        let retentionCutoff = calendar.date(byAdding: .day, value: -182, to: referenceDate) ?? referenceDate.addingTimeInterval(-182 * 86_400)
        let recentMetricCutoff = calendar.date(byAdding: .day, value: -14, to: referenceDate) ?? referenceDate.addingTimeInterval(-14 * 86_400)
        let mergedSamples = mergedHRVSamples(live: samples ?? [], imported: importedSnapshot.samples ?? [])
            .filter { $0.date >= retentionCutoff }
            .sorted { $0.date < $1.date }
        let mergedRestingSeries = mergedMetricPoints(live: restingHeartRateSeries ?? [], imported: importedSnapshot.restingHeartRateSeries ?? [])
            .filter { $0.date >= retentionCutoff }
            .sorted { $0.date < $1.date }
        let mergedSleepNights = mergedSleepNights(live: sleepNights ?? [], imported: importedSnapshot.sleepNights ?? [], calendar: calendar)
            .filter { $0.end >= retentionCutoff }
            .sorted { $0.end < $1.end }
        let resting = AnalyticsEngine.latestMetricValue(mergedRestingSeries.filter { $0.date >= recentMetricCutoff })
        let respiratoryCandidates = [
            (value: respiratoryRate, date: respiratoryRateRecordedAt),
            (value: importedSnapshot.respiratoryRate, date: importedSnapshot.respiratoryRateRecordedAt)
        ].compactMap { candidate -> (value: Double, date: Date)? in
            guard let value = candidate.value, let date = candidate.date, value.isFinite, value > 0, date >= recentMetricCutoff else { return nil }
            return (value: value, date: date)
        }
        let respiratory = respiratoryCandidates.max { $0.date < $1.date }
        let sleepHours = AnalyticsEngine.latestSleepHours(sleepNights: mergedSleepNights, wakeDayContaining: referenceDate, calendar: calendar)
        let importAge = importedSnapshot.healthExportImportedAt.map { referenceDate.timeIntervalSince($0) } ?? .infinity
        let preserveRecentRollingMetrics = importAge >= 0 && importAge <= 86_400
        var merged = AnalyticsEngine.makeSnapshot(
            samples: mergedSamples,
            restingHeartRate: resting,
            respiratoryRate: respiratory?.value,
            respiratoryRateRecordedAt: respiratory?.date,
            sleepHours: sleepHours,
            mindfulMinutes: mindfulMinutes ?? (preserveRecentRollingMetrics ? importedSnapshot.mindfulMinutes : nil),
            workoutMinutes7: workoutMinutes7 ?? (preserveRecentRollingMetrics ? importedSnapshot.workoutMinutes7 : nil),
            restingHeartRateSeries: mergedRestingSeries,
            sleepNights: mergedSleepNights,
            referenceDate: referenceDate,
            calendar: calendar
        )
        merged.unavailableMetrics = unavailableMetrics
        merged.healthExportImportedAt = importedSnapshot.healthExportImportedAt
        return merged
    }

    private func mergedHRVSamples(live: [HRVSample], imported: [HRVSample]) -> [HRVSample] {
        var accepted: [HRVSample] = []
        var windowStart = 0
        for sample in (live + imported).sorted(by: { $0.date < $1.date }) {
            while windowStart < accepted.count && sample.date.timeIntervalSince(accepted[windowStart].date) > 1 {
                windowStart += 1
            }
            var duplicateIndex: Int?
            for index in windowStart..<accepted.count
            where accepted[index].sourceName == sample.sourceName
                && (accepted[index].sourceIdentifier == nil || sample.sourceIdentifier == nil || accepted[index].sourceIdentifier == sample.sourceIdentifier)
                && abs(accepted[index].milliseconds - sample.milliseconds) < 0.5 {
                duplicateIndex = index
                break
            }
            if let duplicateIndex {
                if accepted[duplicateIndex].sourceIdentifier == nil && sample.sourceIdentifier != nil {
                    accepted[duplicateIndex].sourceIdentifier = sample.sourceIdentifier
                }
                continue
            }
            accepted.append(sample)
        }
        return accepted
    }

    private func mergedMetricPoints(live: [MetricPoint], imported: [MetricPoint]) -> [MetricPoint] {
        var accepted: [MetricPoint] = []
        var windowStart = 0
        for point in (live + imported).sorted(by: { $0.date < $1.date }) {
            while windowStart < accepted.count && point.date.timeIntervalSince(accepted[windowStart].date) > 1 {
                windowStart += 1
            }
            var isDuplicate = false
            for index in windowStart..<accepted.count where abs(accepted[index].value - point.value) < 0.01 {
                isDuplicate = true
                break
            }
            if isDuplicate { continue }
            accepted.append(point)
        }
        return accepted
    }

    private func mergedSleepNights(live: [SleepNight], imported: [SleepNight], calendar: Calendar) -> [SleepNight] {
        var nightsByWakeDay: [Date: SleepNight] = [:]
        for night in live {
            nightsByWakeDay[calendar.startOfDay(for: night.end)] = night
        }
        for night in imported {
            let wakeDay = calendar.startOfDay(for: night.end)
            if nightsByWakeDay[wakeDay] == nil {
                nightsByWakeDay[wakeDay] = night
            }
        }
        return Array(nightsByWakeDay.values)
    }

    private mutating func refreshMetricDerivedContent() {
        var alignmentCalendar = Calendar.current
        if let identifier = aggregationTimeZoneIdentifier, let timeZone = TimeZone(identifier: identifier) {
            alignmentCalendar.timeZone = timeZone
        }
        if let sleepNights {
            analysis.sleepCorrelation = AnalyticsEngine.sleepCorrelation(daily: daily, sleepNights: sleepNights, calendar: alignmentCalendar)
        } else {
            analysis.sleepCorrelation = nil
        }
        if let restingHeartRateSeries {
            analysis.restingHeartRateCorrelation = AnalyticsEngine.restingHeartRateCorrelation(daily: daily, series: restingHeartRateSeries, calendar: alignmentCalendar)
        } else {
            analysis.restingHeartRateCorrelation = nil
        }
        insights = AnalyticsEngine.insights(
            for: analysis,
            sleepHours: sleepHours,
            restingHeartRate: restingHeartRate,
            daily: daily,
            restingHeartRateSeries: restingHeartRateSeries,
            sleepNights: sleepNights,
            workoutMinutes7: workoutMinutes7,
            referenceDate: generatedAt,
            calendar: alignmentCalendar
        )
    }

    func isMetricUnavailable(_ kind: SnapshotMetricKind) -> Bool {
        unavailableMetrics?.contains(kind) ?? false
    }

    func hasSameDisplayContent(as other: HRVSnapshot) -> Bool {
        let normalizationID = UUID()
        return normalizedForDisplayComparison(normalizingInsightIDsTo: normalizationID) == other.normalizedForDisplayComparison(normalizingInsightIDsTo: normalizationID)
    }

    func hasSameWidgetContent(as other: HRVSnapshot) -> Bool {
        let normalizationID = UUID()
        var lhs = normalizedForDisplayComparison(normalizingInsightIDsTo: normalizationID)
        var rhs = other.normalizedForDisplayComparison(normalizingInsightIDsTo: normalizationID)
        lhs.respiratoryRate = nil
        rhs.respiratoryRate = nil
        lhs.respiratoryRateRecordedAt = nil
        rhs.respiratoryRateRecordedAt = nil
        lhs.mindfulMinutes = nil
        rhs.mindfulMinutes = nil
        lhs.restingHeartRateSeries = nil
        rhs.restingHeartRateSeries = nil
        lhs.sleepNights = nil
        rhs.sleepNights = nil
        return lhs == rhs
    }

    private func normalizedForDisplayComparison(normalizingInsightIDsTo normalizationID: UUID) -> HRVSnapshot {
        var copy = self
        let normalizationDate = Date(timeIntervalSince1970: 0)
        copy.generatedAt = normalizationDate
        copy.analysis.generatedAt = normalizationDate
        copy.samples = nil
        for index in copy.insights.indices { copy.insights[index].id = normalizationID }
        return copy
    }

}

