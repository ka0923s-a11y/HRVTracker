import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

public enum HealthExportImportError: Error, Equatable, Sendable {
    case unreadableFile
    case invalidXML
    case notHealthExport
    case noHRVSamples
    case importInProgress
}

public struct HealthExportImportResult: Sendable, Hashable {
    public var snapshot: HRVSnapshot
    public var hrvSampleCount: Int
    public var restingHeartRateCount: Int
    public var sleepIntervalCount: Int
    public var mindfulSessionCount: Int
    public var workoutCount: Int
    public var latestRecordDate: Date?

    public init(
        snapshot: HRVSnapshot,
        hrvSampleCount: Int,
        restingHeartRateCount: Int,
        sleepIntervalCount: Int,
        mindfulSessionCount: Int,
        workoutCount: Int,
        latestRecordDate: Date?
    ) {
        self.snapshot = snapshot
        self.hrvSampleCount = hrvSampleCount
        self.restingHeartRateCount = restingHeartRateCount
        self.sleepIntervalCount = sleepIntervalCount
        self.mindfulSessionCount = mindfulSessionCount
        self.workoutCount = workoutCount
        self.latestRecordDate = latestRecordDate
    }
}

public enum HealthExportParser {
    public static func parse(at url: URL, days: Int = 180, referenceDate: Date = Date(), calendar: Calendar = .current) throws -> HealthExportImportResult {
        if hasUnclosedHealthDataRoot(at: url) {
            throw HealthExportImportError.invalidXML
        }
        guard let parser = XMLParser(contentsOf: url) else {
            throw HealthExportImportError.unreadableFile
        }
        return try parse(parser: parser, days: days, referenceDate: referenceDate, calendar: calendar)
    }

    public static func parse(data: Data, days: Int = 180, referenceDate: Date = Date(), calendar: Calendar = .current) throws -> HealthExportImportResult {
        if data.contains(Data("<HealthData".utf8)) && !data.contains(Data("</HealthData>".utf8)) {
            throw HealthExportImportError.invalidXML
        }
        return try parse(parser: XMLParser(data: data), days: days, referenceDate: referenceDate, calendar: calendar)
    }

    private static func hasUnclosedHealthDataRoot(at url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        let head = handle.readData(ofLength: 64 * 1_024)
        guard head.contains(Data("<HealthData".utf8)) else { return false }
        let fileSize = (try? handle.seekToEnd()) ?? 0
        let tailLength = min(fileSize, 8 * 1_024)
        guard fileSize > 0, tailLength > 0 else { return true }
        try? handle.seek(toOffset: fileSize - tailLength)
        let tail = handle.readData(ofLength: Int(tailLength))
        return !tail.contains(Data("</HealthData>".utf8))
    }

    private static func parse(parser: XMLParser, days: Int, referenceDate: Date, calendar: Calendar) throws -> HealthExportImportResult {
        let delegate = HealthExportDelegate(days: days, referenceDate: referenceDate)
        parser.delegate = delegate
        parser.shouldResolveExternalEntities = false
        guard parser.parse() else {
            throw HealthExportImportError.invalidXML
        }
        return try delegate.makeResult(referenceDate: referenceDate, calendar: calendar)
    }
}

private final class HealthExportDelegate: NSObject, XMLParserDelegate {
    private let cutoff: Date
    private let recentActivityCutoff: Date
    private var sawHealthData = false
    private var hrvSamples: [HRVSample] = []
    private var hrvKeys: Set<String> = []
    private var restingPoints: [MetricPoint] = []
    private var restingKeys: Set<String> = []
    private var respiratoryPoints: [MetricPoint] = []
    private var respiratoryKeys: Set<String> = []
    private var sleepIntervals: [SleepInterval] = []
    private var mindfulIntervals: [(start: Date, end: Date)] = []
    private var workoutMinutes: [(end: Date, minutes: Double)] = []
    private var latestRecordDate: Date?

    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        return formatter
    }()

    private let fractionalDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSSSSS Z"
        return formatter
    }()

    init(days: Int, referenceDate: Date) {
        cutoff = referenceDate.addingTimeInterval(-TimeInterval(max(1, days) + 2) * 86_400)
        recentActivityCutoff = referenceDate.addingTimeInterval(-7 * 86_400)
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        if elementName == "HealthData" {
            sawHealthData = true
            return
        }
        guard sawHealthData else { return }
        switch elementName {
        case "Record":
            handleRecord(attributeDict)
        case "Workout":
            handleWorkout(attributeDict)
        default:
            break
        }
    }

    private func handleRecord(_ attributes: [String: String]) {
        guard let type = attributes["type"],
              let start = parseDate(attributes["startDate"]),
              let end = parseDate(attributes["endDate"]) else { return }
        latestRecordDate = max(latestRecordDate ?? end, end)
        guard end >= cutoff else { return }

        switch type {
        case "HKQuantityTypeIdentifierHeartRateVariabilitySDNN":
            guard let value = parsePositiveFinite(attributes["value"]) else { return }
            let sourceName = normalizedSourceName(attributes["sourceName"])
            let key = "\(start.timeIntervalSince1970)|\(value)|\(sourceName)"
            guard hrvKeys.insert(key).inserted else { return }
            hrvSamples.append(HRVSample(date: start, milliseconds: value, sourceName: sourceName))
        case "HKQuantityTypeIdentifierRestingHeartRate":
            guard let value = parsePositiveFinite(attributes["value"]) else { return }
            let key = "\(start.timeIntervalSince1970)|\(value)"
            guard restingKeys.insert(key).inserted else { return }
            restingPoints.append(MetricPoint(date: start, value: value))
        case "HKQuantityTypeIdentifierRespiratoryRate":
            guard let value = parsePositiveFinite(attributes["value"]) else { return }
            let key = "\(start.timeIntervalSince1970)|\(value)"
            guard respiratoryKeys.insert(key).inserted else { return }
            respiratoryPoints.append(MetricPoint(date: start, value: value))
        case "HKCategoryTypeIdentifierSleepAnalysis":
            guard let value = attributes["value"], isSleepSessionValue(value), end > start else { return }
            sleepIntervals.append(SleepInterval(start: start, end: end, isAsleep: isAsleepValue(value)))
        case "HKCategoryTypeIdentifierMindfulSession":
            guard end > start else { return }
            mindfulIntervals.append((start: start, end: end))
        default:
            break
        }
    }

    private func handleWorkout(_ attributes: [String: String]) {
        guard let start = parseDate(attributes["startDate"]),
              let end = parseDate(attributes["endDate"]) else { return }
        latestRecordDate = max(latestRecordDate ?? end, end)
        guard end >= cutoff else { return }

        let minutes: Double?
        if let duration = parsePositiveFinite(attributes["duration"]) {
            switch attributes["durationUnit"] {
            case "sec": minutes = duration / 60
            case "hr": minutes = duration * 60
            default: minutes = duration
            }
        } else if end > start {
            minutes = end.timeIntervalSince(start) / 60
        } else {
            minutes = nil
        }
        if let minutes, minutes.isFinite, minutes > 0 {
            workoutMinutes.append((end: end, minutes: minutes))
        }
    }

    func makeResult(referenceDate: Date, calendar: Calendar) throws -> HealthExportImportResult {
        guard sawHealthData else {
            throw HealthExportImportError.notHealthExport
        }
        let sortedSamples = hrvSamples.sorted { $0.date < $1.date }
        guard !sortedSamples.isEmpty else {
            throw HealthExportImportError.noHRVSamples
        }

        let sortedResting = restingPoints.sorted { $0.date < $1.date }
        let restingRecentCutoff = referenceDate.addingTimeInterval(-14 * 86_400)
        let resting = AnalyticsEngine.latestMetricValue(sortedResting.filter { $0.date >= restingRecentCutoff })
        let respiratory = respiratoryPoints
            .filter { $0.date >= restingRecentCutoff }
            .max { $0.date < $1.date }
        let nights = sleepNights(calendar: calendar)
        let sleepHours = AnalyticsEngine.latestSleepHours(sleepNights: nights, wakeDayContaining: referenceDate, calendar: calendar)
        let recentMindfulSeconds = Statistics.mergedDuration(mindfulIntervals.filter { $0.end >= recentActivityCutoff })
        let mindfulMinutes = recentMindfulSeconds > 0 ? recentMindfulSeconds / 60 : nil
        let recentWorkoutValues = workoutMinutes.filter { $0.end >= recentActivityCutoff }.map { $0.minutes }
        let recentWorkoutMinutes = recentWorkoutValues.isEmpty ? nil : recentWorkoutValues.reduce(0, +)
        var snapshot = AnalyticsEngine.makeSnapshot(
            samples: sortedSamples,
            restingHeartRate: resting,
            respiratoryRate: respiratory?.value,
            respiratoryRateRecordedAt: respiratory?.date,
            sleepHours: sleepHours,
            mindfulMinutes: mindfulMinutes,
            workoutMinutes7: recentWorkoutMinutes,
            restingHeartRateSeries: sortedResting.isEmpty ? nil : sortedResting,
            sleepNights: nights.isEmpty ? nil : nights,
            referenceDate: referenceDate,
            calendar: calendar
        )
        snapshot.healthExportImportedAt = referenceDate
        return HealthExportImportResult(
            snapshot: snapshot,
            hrvSampleCount: sortedSamples.count,
            restingHeartRateCount: sortedResting.count,
            sleepIntervalCount: sleepIntervals.count,
            mindfulSessionCount: mindfulIntervals.count,
            workoutCount: workoutMinutes.count,
            latestRecordDate: latestRecordDate
        )
    }

    private func sleepNights(calendar: Calendar) -> [SleepNight] {
        let intervalsByDay = SleepEpisodeBuilder.nightsByWakeDay(from: sleepIntervals, calendar: calendar)
        return intervalsByDay.keys.sorted().compactMap { day in
            guard let intervals = intervalsByDay[day] else { return nil }
            let seconds = Statistics.mergedDuration(intervals)
            guard seconds > 0 else { return nil }
            return SleepNight(
                start: intervals.map(\.start).min() ?? day,
                end: intervals.map(\.end).max() ?? day,
                hours: seconds / 3_600
            )
        }
    }

    private func parseDate(_ string: String?) -> Date? {
        guard let string else { return nil }
        return dateFormatter.date(from: string) ?? fractionalDateFormatter.date(from: string)
    }

    private func parsePositiveFinite(_ string: String?) -> Double? {
        guard let string, let value = Double(string), value.isFinite, value > 0 else { return nil }
        return value
    }

    private func normalizedSourceName(_ sourceName: String?) -> String {
        let trimmed = sourceName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "不明な提供元" : trimmed
    }

    private func isSleepSessionValue(_ value: String) -> Bool {
        isAsleepValue(value) || value == "HKCategoryValueSleepAnalysisAwake" || value == "HKCategoryValueSleepAnalysisInBed"
    }

    private func isAsleepValue(_ value: String) -> Bool {
        [
            "HKCategoryValueSleepAnalysisAsleep",
            "HKCategoryValueSleepAnalysisAsleepUnspecified",
            "HKCategoryValueSleepAnalysisAsleepCore",
            "HKCategoryValueSleepAnalysisAsleepDeep",
            "HKCategoryValueSleepAnalysisAsleepREM"
        ].contains(value)
    }
}
