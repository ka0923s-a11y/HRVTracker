import Foundation
import HRVTrackerCore

public enum HealthServiceError: Error, Sendable {
    case healthDataUnavailable
    case missingQuantityType
    case missingCategoryType
    case mindfulWritingUnsupported
    case invalidMindfulSessionTime
}

public protocol HealthDataServicing: Sendable {
    func requestAuthorization() async throws -> Bool
    func fetchHRVSamples(days: Int) async throws -> [HRVSample]
    func latestRestingHeartRate() async throws -> Double?
    func latestRespiratoryRate() async throws -> Double?
    func sleepHoursLastNight() async throws -> Double?
    func mindfulMinutes(days: Int) async throws -> Double?
    func fetchRestingHeartRateSeries(days: Int) async throws -> [MetricPoint]
    func fetchSleepNights(days: Int) async throws -> [SleepNight]
    func workoutMinutes(days: Int) async throws -> Double?
    func recordMindfulSession(start: Date, end: Date) async throws
}

#if canImport(HealthKit)
@preconcurrency import HealthKit

public actor HealthKitService: HealthDataServicing {
    private let store = HKHealthStore()

    public init() {}

    public func requestAuthorization() async throws -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthServiceError.healthDataUnavailable
        }

        var readTypes = Set<HKObjectType>()
        for identifier: HKQuantityTypeIdentifier in [
            .heartRateVariabilitySDNN,
            .restingHeartRate,
            .respiratoryRate
        ] {
            guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else {
                throw HealthServiceError.missingQuantityType
            }
            readTypes.insert(type)
        }
        for identifier: HKCategoryTypeIdentifier in [.sleepAnalysis, .mindfulSession] {
            guard let type = HKCategoryType.categoryType(forIdentifier: identifier) else {
                throw HealthServiceError.missingCategoryType
            }
            readTypes.insert(type)
        }

        readTypes.insert(HKObjectType.workoutType())

        #if os(watchOS)
        var shareTypes = Set<HKSampleType>()
        if let mindful = HKCategoryType.categoryType(forIdentifier: .mindfulSession) {
            shareTypes.insert(mindful)
        }
        #else
        let shareTypes = Set<HKSampleType>()
        #endif

        _ = try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
        return true
    }

    public func fetchHRVSamples(days: Int) async throws -> [HRVSample] {
        guard let type = HKQuantityType.quantityType(forIdentifier: .heartRateVariabilitySDNN) else {
            throw HealthServiceError.missingQuantityType
        }
        let start = Calendar.current.date(byAdding: .day, value: -days, to: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: [.strictStartDate])
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
        let samples = try await querySamples(type: type, predicate: predicate, sort: sort, limit: HKObjectQueryNoLimit)
        let unit = HKUnit.secondUnit(with: .milli)
        return samples.compactMap { sample in
            guard let quantity = sample as? HKQuantitySample else { return nil }
            return HRVSample(
                id: quantity.uuid,
                date: quantity.startDate,
                milliseconds: quantity.quantity.doubleValue(for: unit),
                sourceName: quantity.sourceRevision.source.name
            )
        }
    }

    public func latestRestingHeartRate() async throws -> Double? {
        try await latestQuantity(identifier: .restingHeartRate, unit: HKUnit.count().unitDivided(by: .minute()))
    }

    public func latestRespiratoryRate() async throws -> Double? {
        try await latestQuantity(identifier: .respiratoryRate, unit: HKUnit.count().unitDivided(by: .minute()))
    }

    public func sleepHoursLastNight() async throws -> Double? {
        guard let type = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) else {
            throw HealthServiceError.missingCategoryType
        }
        let calendar = Calendar.current
        let now = Date()
        guard let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: now),
              let start = calendar.date(byAdding: .hour, value: -18, to: noon) else { return nil }
        let end = min(now, noon)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
        let samples = try await querySamples(type: type, predicate: predicate, sort: nil, limit: HKObjectQueryNoLimit)
        let intervals = samples.compactMap { sample -> (start: Date, end: Date)? in
            guard let category = sample as? HKCategorySample, isAsleep(category.value) else { return nil }
            return (start: category.startDate, end: category.endDate)
        }
        let seconds = Statistics.mergedDuration(intervals)
        return seconds > 0 ? seconds / 3600 : nil
    }

    public func mindfulMinutes(days: Int) async throws -> Double? {
        guard let type = HKCategoryType.categoryType(forIdentifier: .mindfulSession) else {
            throw HealthServiceError.missingCategoryType
        }
        let start = Calendar.current.date(byAdding: .day, value: -days, to: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: [.strictStartDate])
        let samples = try await querySamples(type: type, predicate: predicate, sort: nil, limit: HKObjectQueryNoLimit)
        let seconds = Statistics.mergedDuration(samples.map { (start: $0.startDate, end: $0.endDate) })
        return seconds > 0 ? seconds / 60 : nil
    }

    public func fetchRestingHeartRateSeries(days: Int) async throws -> [MetricPoint] {
        try await quantitySeries(identifier: .restingHeartRate, unit: HKUnit.count().unitDivided(by: .minute()), days: days)
    }

    public func fetchSleepNights(days: Int) async throws -> [SleepNight] {
        guard let type = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) else {
            throw HealthServiceError.missingCategoryType
        }
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: -days, to: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: [.strictStartDate])
        let samples = try await querySamples(type: type, predicate: predicate, sort: nil, limit: HKObjectQueryNoLimit)
        let sleepIntervals = samples.compactMap { sample -> SleepInterval? in
            guard let category = sample as? HKCategorySample, isAsleep(category.value) else { return nil }
            return SleepInterval(start: category.startDate, end: category.endDate)
        }
        let intervalsByDay = SleepEpisodeBuilder.nightsByWakeDay(from: sleepIntervals, calendar: calendar)

        return intervalsByDay.keys.sorted().compactMap { day in
            guard let intervals = intervalsByDay[day] else { return nil }
            let seconds = Statistics.mergedDuration(intervals)
            guard seconds > 0 else { return nil }
            return SleepNight(
                start: intervals.map { $0.start }.min() ?? day,
                end: intervals.map { $0.end }.max() ?? day,
                hours: seconds / 3600
            )
        }
    }

    public func workoutMinutes(days: Int) async throws -> Double? {
        let type = HKObjectType.workoutType()
        let start = Calendar.current.date(byAdding: .day, value: -days, to: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: [.strictStartDate])
        let samples = try await querySamples(type: type, predicate: predicate, sort: nil, limit: HKObjectQueryNoLimit)
        let seconds = samples.compactMap { ($0 as? HKWorkout)?.duration }.reduce(0, +)
        return seconds > 0 ? seconds / 60 : nil
    }

    public func recordMindfulSession(start: Date, end: Date) async throws {
        guard end > start else {
            throw HealthServiceError.invalidMindfulSessionTime
        }
        #if os(watchOS)
        guard let type = HKCategoryType.categoryType(forIdentifier: .mindfulSession) else {
            throw HealthServiceError.missingCategoryType
        }
        let sample = HKCategorySample(type: type, value: HKCategoryValue.notApplicable.rawValue, start: start, end: end)
        try await store.save(sample)
        #else
        throw HealthServiceError.mindfulWritingUnsupported
        #endif
    }

    private func quantitySeries(identifier: HKQuantityTypeIdentifier, unit: HKUnit, days: Int) async throws -> [MetricPoint] {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else {
            throw HealthServiceError.missingQuantityType
        }
        let start = Calendar.current.date(byAdding: .day, value: -days, to: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: [.strictStartDate])
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
        let samples = try await querySamples(type: type, predicate: predicate, sort: sort, limit: HKObjectQueryNoLimit)
        return samples.compactMap { sample in
            guard let quantity = sample as? HKQuantitySample else { return nil }
            return MetricPoint(id: quantity.uuid, date: quantity.startDate, value: quantity.quantity.doubleValue(for: unit))
        }
    }

    private func latestQuantity(identifier: HKQuantityTypeIdentifier, unit: HKUnit) async throws -> Double? {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else {
            throw HealthServiceError.missingQuantityType
        }
        let start = Calendar.current.date(byAdding: .day, value: -14, to: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: [.strictStartDate])
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
        let samples = try await querySamples(type: type, predicate: predicate, sort: sort, limit: 1)
        guard let quantity = samples.first as? HKQuantitySample else { return nil }
        return quantity.quantity.doubleValue(for: unit)
    }

    private func querySamples(type: HKSampleType, predicate: NSPredicate?, sort: NSSortDescriptor?, limit: Int) async throws -> [HKSample] {
        try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: limit,
                sortDescriptors: sort.map { [$0] }
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: samples ?? [])
                }
            }
            store.execute(query)
        }
    }

    private func isAsleep(_ value: Int) -> Bool {
        let asleepValues: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue
        ]
        return asleepValues.contains(value)
    }
}
#else
public actor HealthKitService: HealthDataServicing {
    public init() {}
    public func requestAuthorization() async throws -> Bool { false }
    public func fetchHRVSamples(days: Int) async throws -> [HRVSample] { [] }
    public func latestRestingHeartRate() async throws -> Double? { nil }
    public func latestRespiratoryRate() async throws -> Double? { nil }
    public func sleepHoursLastNight() async throws -> Double? { nil }
    public func mindfulMinutes(days: Int) async throws -> Double? { nil }
    public func fetchRestingHeartRateSeries(days: Int) async throws -> [MetricPoint] { [] }
    public func fetchSleepNights(days: Int) async throws -> [SleepNight] { [] }
    public func workoutMinutes(days: Int) async throws -> Double? { nil }
    public func recordMindfulSession(start: Date, end: Date) async throws {}
}
#endif
