import Foundation

public enum AnalyticsEngine {
    public static func isoDayKey(for date: Date, calendar: Calendar = .current) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let components = gregorian.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }

    public static func dailyAggregates(from samples: [HRVSample], calendar: Calendar = .current) -> [DailyHRV] {
        let grouped = Dictionary(grouping: samples) { calendar.startOfDay(for: $0.date) }
        return grouped.compactMap { date, daySamples in
            let values = daySamples.map(\.milliseconds).filter { $0.isFinite && $0 > 0 }
            guard !values.isEmpty else { return nil }
            let morningValues = daySamples.filter { sample in
                let hour = calendar.component(.hour, from: sample.date)
                return (4...10).contains(hour)
            }.map(\.milliseconds).filter { $0.isFinite && $0 > 0 }
            return DailyHRV(
                date: date,
                dayKey: isoDayKey(for: date, calendar: calendar),
                mean: Statistics.mean(values) ?? 0,
                minimum: values.min() ?? 0,
                maximum: values.max() ?? 0,
                sampleCount: values.count,
                morningMean: Statistics.mean(morningValues)
            )
        }.sorted { $0.date < $1.date }
    }

    public static func trailingDayStarts(count: Int, endingAt referenceDate: Date, calendar: Calendar = .current) -> [Date] {
        guard count > 0 else { return [] }
        var current = calendar.startOfDay(for: referenceDate)
        var dates = [current]
        while dates.count < count {
            guard let previous = calendar.date(byAdding: .day, value: -1, to: current) else { break }
            let normalizedPrevious = calendar.startOfDay(for: previous)
            guard normalizedPrevious != current else { break }
            dates.append(normalizedPrevious)
            current = normalizedPrevious
        }
        return dates
    }

    public static func missingDayStats(daily: [DailyHRV], withinDays days: Int, endingAt referenceDate: Date = Date(), calendar: Calendar = .current) -> MissingDayStats {
        guard days > 0 else { return MissingDayStats(missingCount: 0, longestRun: 0, pendingToday: false) }
        let today = calendar.startOfDay(for: referenceDate)
        let recordedDays = Set(daily.map { calendar.startOfDay(for: $0.date) })
        var missingCount = 0
        var currentRun = 0
        var longestRun = 0
        var pendingToday = false
        for date in trailingDayStarts(count: days, endingAt: today, calendar: calendar).reversed() {
            if recordedDays.contains(date) {
                currentRun = 0
            } else if date == today {
                pendingToday = true
            } else {
                missingCount += 1
                currentRun += 1
                longestRun = max(longestRun, currentRun)
            }
        }
        return MissingDayStats(missingCount: missingCount, longestRun: longestRun, pendingToday: pendingToday)
    }

    public static func assessTrend(daily: [DailyHRV], calendar: Calendar = .current) -> TrendAssessment {
        let sortedDaily = daily.sorted { $0.date < $1.date }
        let firstDay = sortedDaily.first.map { calendar.startOfDay(for: $0.date) }
        let slope = Statistics.linearSlope(points: sortedDaily.map {
            let day = calendar.startOfDay(for: $0.date)
            let dayIndex = firstDay.flatMap { calendar.dateComponents([.day], from: $0, to: day).day } ?? 0
            return (x: Double(dayIndex), y: $0.preferredMean)
        })
        let direction: TrendDirection
        if sortedDaily.count < 4 {
            direction = .insufficient
        } else if let slope, slope > 0.45 {
            direction = .rising
        } else if let slope, slope < -0.45 {
            direction = .falling
        } else {
            direction = .stable
        }
        return TrendAssessment(direction: direction, slopePerDay: slope)
    }

    public static func weeklyComparison(daily: [DailyHRV], endingAt referenceDate: Date = Date(), calendar: Calendar = .current) -> WeeklyHRVComparison {
        let today = calendar.startOfDay(for: referenceDate)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today).map { calendar.startOfDay(for: $0) } ?? today
        guard let unnormalizedCurrentStart = calendar.date(byAdding: .day, value: -6, to: today) else {
            return WeeklyHRVComparison(currentMean: nil, previousMean: nil, deltaPercent: nil, currentDayCount: 0, previousDayCount: 0)
        }
        let currentStart = calendar.startOfDay(for: unnormalizedCurrentStart)
        let currentValues = trailingValues(from: daily, days: 7, endingBefore: tomorrow, calendar: calendar)
        let previousValues = trailingValues(from: daily, days: 7, endingBefore: currentStart, calendar: calendar)
        let currentMean = Statistics.mean(currentValues)
        let previousMean = Statistics.mean(previousValues)
        let delta: Double?
        if let currentMean, let previousMean, previousMean > 0, currentValues.count >= 4, previousValues.count >= 4 {
            delta = ((currentMean - previousMean) / previousMean) * 100
        } else {
            delta = nil
        }
        return WeeklyHRVComparison(
            currentMean: currentMean,
            previousMean: previousMean,
            deltaPercent: delta,
            currentDayCount: currentValues.count,
            previousDayCount: previousValues.count
        )
    }


    public static func weekdayWeekendComparison(daily: [DailyHRV], withinDays days: Int = 28, endingAt referenceDate: Date = Date(), calendar: Calendar = .current) -> WeekdayWeekendHRVComparison {
        let endDay = calendar.startOfDay(for: referenceDate)
        guard let unnormalizedStart = calendar.date(byAdding: .day, value: -days, to: endDay) else {
            return WeekdayWeekendHRVComparison(weekdayMean: nil, weekendMean: nil, deltaPercent: nil, weekdayDayCount: 0, weekendDayCount: 0)
        }
        let start = calendar.startOfDay(for: unnormalizedStart)
        var weekdayValues: [Double] = []
        var weekendValues: [Double] = []
        for day in daily where day.date >= start && day.date < endDay {
            if calendar.isDateInWeekend(day.date) {
                weekendValues.append(day.preferredMean)
            } else {
                weekdayValues.append(day.preferredMean)
            }
        }
        let weekdayMean = Statistics.mean(weekdayValues)
        let weekendMean = Statistics.mean(weekendValues)
        let delta: Double?
        if let weekdayMean, let weekendMean, weekdayMean > 0, weekdayValues.count >= 3, weekendValues.count >= 3 {
            delta = ((weekendMean - weekdayMean) / weekdayMean) * 100
        } else {
            delta = nil
        }
        return WeekdayWeekendHRVComparison(
            weekdayMean: weekdayMean,
            weekendMean: weekendMean,
            deltaPercent: delta,
            weekdayDayCount: weekdayValues.count,
            weekendDayCount: weekendValues.count
        )
    }


    public static func baselineRecordCount(daily: [DailyHRV], days: Int = 28, endingAt referenceDate: Date = Date(), calendar: Calendar = .current) -> Int {
        let endDay = calendar.startOfDay(for: referenceDate)
        return trailingValues(from: daily, days: days, endingBefore: endDay, calendar: calendar).count
    }

    private static func projectedBaselineCompletionDays(daily: [DailyHRV], targetDays: Int, endingAt referenceDate: Date, calendar: Calendar) -> Int {
        let today = calendar.startOfDay(for: referenceDate)
        let recordedDays = Set(daily.map { calendar.startOfDay(for: $0.date) })
        for offset in 1...targetDays {
            guard let futureReference = calendar.date(byAdding: .day, value: offset, to: today),
                  let unnormalizedWindowStart = calendar.date(byAdding: .day, value: -targetDays, to: futureReference) else { continue }
            let endDay = calendar.startOfDay(for: futureReference)
            var day = calendar.startOfDay(for: unnormalizedWindowStart)
            var projectedCount = 0
            while day < endDay {
                let assumedFutureRecord = day >= today && day < endDay
                if recordedDays.contains(day) || assumedFutureRecord {
                    projectedCount += 1
                }
                guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = calendar.startOfDay(for: nextDay)
            }
            if projectedCount >= targetDays {
                return offset
            }
        }
        return targetDays
    }

    public static func baselineMaturity(daily: [DailyHRV], targetDays: Int = 28, endingAt referenceDate: Date = Date(), calendar: Calendar = .current) -> BaselineMaturity {
        let target = max(1, targetDays)
        let count = min(baselineRecordCount(daily: daily, days: target, endingAt: referenceDate, calendar: calendar), target)
        let remaining = count >= target ? 0 : projectedBaselineCompletionDays(daily: daily, targetDays: target, endingAt: referenceDate, calendar: calendar)
        let stage: BaselineMaturityStage
        let detail: String
        let nextAction: String
        if count == 0 {
            stage = .starting
            let hasRecordedToday = daily.contains { calendar.isDate($0.date, inSameDayAs: referenceDate) }
            detail = hasRecordedToday
                ? "今日の記録は比較の公平さを保つため、完了した日になるまでベースラインへ含めません。まずは同じ条件で記録を続けることが大切です。"
                : "まだ比較用の記録がありません。最初の数日はスコアよりも、同じ条件で記録を集めることが大切です。"
            nextAction = "Apple Watchを装着して眠るか、純正マインドフルネスAppの呼吸セッションでHRVを記録してください。"
        } else if count < 7 {
            stage = .firstWeek
            detail = "記録を集め始めています。この時期の差は測定時間や体調の影響を強く受けるため、傾向の断定はまだ避けます。"
            nextAction = "睡眠中または起床直後など、同じ時間帯の記録を増やしてください。"
        } else if count < 14 {
            stage = .earlyComparison
            detail = "短期のいつもの水準が見え始めています。ただし28日分そろうまでは、週末・疲労・季節差を十分に反映しません。"
            nextAction = "現在の記録習慣を続け、午前帯の記録を優先してください。"
        } else if count < target {
            stage = .strengthening
            detail = "ベースラインの精度が高まっています。今日以降も毎日記録できれば、最短残り\(remaining)日で28日分の個人比較がそろいます。"
            nextAction = "欠測日を減らし、測定時間帯をそろえて残りの記録を集めてください。"
        } else {
            stage = .established
            detail = "28日分の個人ベースラインがそろいました。以降は直近の完了した日へ自動更新され、いつもの自分との比較が安定します。"
            nextAction = "数値の上下は睡眠・運動・測定条件とあわせて確認し、体感を優先してください。"
        }
        return BaselineMaturity(
            completedDayCount: count,
            targetDayCount: target,
            progress: min(1, Double(count) / Double(target)),
            stage: stage,
            daysRemaining: remaining,
            detail: detail,
            nextAction: nextAction
        )
    }


    public static func dailyMeanMetricBaseline(from series: [MetricPoint], days: Int = 14, endingAt referenceDate: Date = Date(), calendar: Calendar = .current) -> Double? {
        let endDay = calendar.startOfDay(for: referenceDate)
        guard let unnormalizedStart = calendar.date(byAdding: .day, value: -days, to: endDay) else { return nil }
        let start = calendar.startOfDay(for: unnormalizedStart)
        var valuesByDay: [Date: [Double]] = [:]
        for point in series where point.date >= start && point.date < endDay && point.value.isFinite && point.value > 0 {
            valuesByDay[calendar.startOfDay(for: point.date), default: []].append(point.value)
        }
        let dailyMeans = valuesByDay.values.compactMap { Statistics.mean($0) }
        return Statistics.mean(dailyMeans)
    }



    private static func validSleepNights(_ sleepNights: [SleepNight]) -> [SleepNight] {
        sleepNights.filter { $0.hours.isFinite && $0.hours > 0 && $0.end > $0.start }
    }

    public static func bedtimeVariabilityMinutes(sleepNights: [SleepNight], count: Int = 7, calendar: Calendar = .current) -> Double? {
        let recent = validSleepNights(sleepNights).sorted { $0.end < $1.end }.suffix(count)
        guard recent.count >= 3 else { return nil }
        let angles = recent.map { night -> Double in
            let components = calendar.dateComponents([.hour, .minute], from: night.start)
            let hour = Double(components.hour ?? 0) + Double(components.minute ?? 0) / 60
            return hour / 24 * 2 * .pi
        }
        let cosineSum = angles.reduce(0) { $0 + cos($1) }
        let sineSum = angles.reduce(0) { $0 + sin($1) }
        let resultantLength = min(1, sqrt(cosineSum * cosineSum + sineSum * sineSum) / Double(angles.count))
        guard resultantLength > 0 else { return 12 * 60 }
        return sqrt(-2 * log(resultantLength)) / (2 * .pi) * 24 * 60
    }

    public static func sleepDurationVariabilityHours(sleepNights: [SleepNight], count: Int = 7) -> Double? {
        let recent = validSleepNights(sleepNights).sorted { $0.end < $1.end }.suffix(count)
        guard recent.count >= 3 else { return nil }
        return Statistics.standardDeviation(recent.map(\.hours))
    }

    public static func latestMetricPoint(_ series: [MetricPoint]) -> MetricPoint? {
        series
            .filter { $0.value.isFinite && $0.value > 0 }
            .max { $0.date < $1.date }
    }

    public static func latestMetricValue(_ series: [MetricPoint]) -> Double? {
        latestMetricPoint(series)?.value
    }

    public static func latestSleepHours(sleepNights: [SleepNight], wakeDayContaining referenceDate: Date, calendar: Calendar = .current) -> Double? {
        let wakeDay = calendar.startOfDay(for: referenceDate)
        return validSleepNights(sleepNights)
            .filter { calendar.startOfDay(for: $0.end) == wakeDay }
            .max { $0.end < $1.end }?
            .hours
    }

    public static func previousSleepBaseline(sleepNights: [SleepNight], latestHours: Double? = nil, count: Int = 7) -> Double? {
        let sorted = validSleepNights(sleepNights).sorted { $0.end < $1.end }
        guard sorted.count > 1 else { return nil }
        let excludesLatestNight: Bool
        if let latestHours, let latestNight = sorted.last {
            excludesLatestNight = abs(latestNight.hours - latestHours) < 0.05
        } else {
            excludesLatestNight = true
        }
        let baselineNights = excludesLatestNight ? sorted.dropLast() : sorted[...]
        return Statistics.mean(baselineNights.suffix(count).map(\.hours))
    }

    public static func measurementTimeDistribution(samples: [HRVSample], calendar: Calendar = .current) -> [MeasurementTimeBucket] {
        let validSamples = samples.filter { $0.milliseconds.isFinite && $0.milliseconds > 0 }
        guard !validSamples.isEmpty else { return [] }
        let definitions = [
            (title: "深夜", rangeDescription: "0〜3時", startHour: 0, endHour: 3),
            (title: "午前帯", rangeDescription: "4〜10時", startHour: 4, endHour: 10),
            (title: "日中", rangeDescription: "11〜17時", startHour: 11, endHour: 17),
            (title: "夜", rangeDescription: "18〜23時", startHour: 18, endHour: 23)
        ]
        return definitions.map { definition in
            let values = validSamples.filter { sample in
                let hour = calendar.component(.hour, from: sample.date)
                return (definition.startHour...definition.endHour).contains(hour)
            }.map(\.milliseconds)
            return MeasurementTimeBucket(
                title: definition.title,
                rangeDescription: definition.rangeDescription,
                startHour: definition.startHour,
                endHour: definition.endHour,
                sampleCount: values.count,
                ratio: Double(values.count) / Double(validSamples.count),
                mean: Statistics.mean(values)
            )
        }
    }

    /// Returns the newest valid samples in deterministic date order without sorting the full measurement history.
    public static func latestSamples(_ samples: [HRVSample], count: Int) -> [HRVSample] {
        guard count > 0 else { return [] }
        var latest: [HRVSample] = []
        latest.reserveCapacity(count + 1)
        for sample in samples where sample.milliseconds.isFinite && sample.milliseconds > 0 {
            let insertionIndex = latest.firstIndex { existing in
                if sample.date != existing.date { return sample.date > existing.date }
                return sample.id.uuidString > existing.id.uuidString
            } ?? latest.count
            guard insertionIndex < count else { continue }
            latest.insert(sample, at: insertionIndex)
            if latest.count > count {
                latest.removeLast()
            }
        }
        return latest
    }

    public static func ambiguousMeasurementSourceIdentifiers(samples: [HRVSample]) -> Set<String> {
        var identitiesByName: [String: Set<String>] = [:]
        for sample in samples where sample.milliseconds.isFinite && sample.milliseconds > 0 {
            let trimmedName = sample.sourceName.trimmingCharacters(in: .whitespacesAndNewlines)
            let sourceName = trimmedName.isEmpty ? "不明な提供元" : trimmedName
            let trimmedIdentifier = sample.sourceIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines)
            let sourceIdentifier = trimmedIdentifier?.isEmpty == false ? trimmedIdentifier! : ""
            identitiesByName[sourceName, default: []].insert(sourceIdentifier)
        }
        var ambiguousIdentifiers = Set<String>()
        for identities in identitiesByName.values where identities.count > 1 {
            for identifier in identities where !identifier.isEmpty {
                ambiguousIdentifiers.insert(identifier)
            }
        }
        return ambiguousIdentifiers
    }

    public static func measurementSourceDistribution(samples: [HRVSample]) -> [MeasurementSourceSummary] {
        let validSamples = samples.filter { $0.milliseconds.isFinite && $0.milliseconds > 0 }
        guard !validSamples.isEmpty else { return [] }
        var grouped: [String: (identifier: String?, count: Int, total: Double, latestAt: Date, latestName: String)] = [:]
        for sample in validSamples {
            let trimmedName = sample.sourceName.trimmingCharacters(in: .whitespacesAndNewlines)
            let sourceName = trimmedName.isEmpty ? "不明な提供元" : trimmedName
            let trimmedIdentifier = sample.sourceIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines)
            let sourceIdentifier = trimmedIdentifier?.isEmpty == false ? trimmedIdentifier : nil
            let key = sourceIdentifier ?? sourceName
            var group = grouped[key] ?? (identifier: sourceIdentifier, count: 0, total: 0, latestAt: .distantPast, latestName: sourceName)
            if group.identifier == nil {
                group.identifier = sourceIdentifier
            }
            group.count += 1
            group.total += sample.milliseconds
            if sample.date > group.latestAt || (sample.date == group.latestAt && sourceName < group.latestName) {
                group.latestAt = sample.date
                group.latestName = sourceName
            }
            grouped[key] = group
        }
        return grouped.map { _, group in
            MeasurementSourceSummary(
                sourceName: group.latestName,
                sourceIdentifier: group.identifier,
                sampleCount: group.count,
                ratio: Double(group.count) / Double(validSamples.count),
                mean: group.count == 0 ? nil : group.total / Double(group.count),
                latestAt: group.latestAt
            )
        }.sorted { left, right in
            if left.sampleCount != right.sampleCount { return left.sampleCount > right.sampleCount }
            if left.latestAt != right.latestAt { return left.latestAt > right.latestAt }
            if left.sourceName != right.sourceName { return left.sourceName < right.sourceName }
            return (left.sourceIdentifier ?? "") < (right.sourceIdentifier ?? "")
        }
    }

    public static func measurementConsistency(daily: [DailyHRV], withinDays days: Int = 14, endingAt referenceDate: Date = Date(), calendar: Calendar = .current) -> MeasurementConsistency {
        let window = windowedDaily(daily, withinDays: days, endingAt: referenceDate, calendar: calendar)
        let morningCount = window.filter { $0.morningMean != nil }.count
        let modes = Set(window.map { $0.morningMean != nil })
        let totalSamples = window.reduce(0) { $0 + $1.sampleCount }
        return MeasurementConsistency(
            recordedDayCount: window.count,
            morningDayCount: morningCount,
            mixedMeasurementModes: modes.count > 1,
            latestUsesMorningMeasurement: daily.max(by: { $0.date < $1.date }).map { $0.morningMean != nil },
            averageSamplesPerRecordedDay: window.isEmpty ? nil : Double(totalSamples) / Double(window.count)
        )
    }

    public static func windowedDaily(_ daily: [DailyHRV], withinDays days: Int, endingAt referenceDate: Date = Date(), calendar: Calendar = .current) -> [DailyHRV] {
        let endDay = calendar.startOfDay(for: referenceDate)
        guard let unnormalizedStartDay = calendar.date(byAdding: .day, value: -(days - 1), to: endDay) else { return [] }
        let startDay = calendar.startOfDay(for: unnormalizedStartDay)
        return daily.filter { $0.date >= startDay && $0.date <= endDay }
    }

    public static func analyse(samples: [HRVSample], referenceDate: Date = Date(), calendar: Calendar = .current) -> HRVAnalysis {
        let sortedSamples = samples
            .filter { $0.milliseconds.isFinite && $0.milliseconds > 0 }
            .sorted { $0.date < $1.date }
        let daily = dailyAggregates(from: sortedSamples, calendar: calendar)
        guard !daily.isEmpty else {
            return HRVAnalysis(generatedAt: referenceDate, recoveryScore: 0, stressScore: 0)
        }

        let today = calendar.startOfDay(for: referenceDate)
        let completedDaily = daily.filter { $0.date < today }
        let baselineSource = completedDaily
        let latestSample = sortedSamples.last
        let latestDaily = daily.last
        let baseline7 = meanBaseline(from: baselineSource, days: 7, endingBefore: today, calendar: calendar)
        let baseline28 = meanBaseline(from: baselineSource, days: 28, endingBefore: today, calendar: calendar)
        let baseline90 = meanBaseline(from: baselineSource, days: 90, endingBefore: today, calendar: calendar)
        let comparisonValue = latestDaily?.preferredMean ?? latestSample?.milliseconds
        let deltaPercent: Double?
        if let comparisonValue, let baseline28, baseline28 > 0 {
            deltaPercent = ((comparisonValue - baseline28) / baseline28) * 100
        } else {
            deltaPercent = nil
        }

        let baselineValues = trailingValues(from: baselineSource, days: 28, endingBefore: today, calendar: calendar)
        let baselineMean = Statistics.mean(baselineValues)
        let baselineSD = Statistics.standardDeviation(baselineValues)
        let zScore: Double?
        if let comparisonValue, let baselineMean, let baselineSD, baselineSD > 0 {
            zScore = (comparisonValue - baselineMean) / baselineSD
        } else {
            zScore = nil
        }

        let recentDaily = windowedDaily(daily, withinDays: 14, endingAt: referenceDate, calendar: calendar)
        let trendAssessment = assessTrend(daily: recentDaily, calendar: calendar)
        let slope = trendAssessment.slopePerDay
        let trend = trendAssessment.direction

        let allDayValues = daily.map(\.preferredMean)
        let volatility: Double?
        if let mean = Statistics.mean(allDayValues), let sd = Statistics.standardDeviation(allDayValues), mean > 0 {
            volatility = (sd / mean) * 100
        } else {
            volatility = nil
        }

        let sortedDailyValues = allDayValues.sorted()
        let consistency: Double?
        if let p25 = Statistics.percentile(sortedDailyValues, percentile: 0.25),
           let p75 = Statistics.percentile(sortedDailyValues, percentile: 0.75),
           let median = Statistics.median(sortedDailyValues), median > 0 {
            let spread = (p75 - p25) / median
            consistency = Statistics.clamped(100 - spread * 100)
        } else {
            consistency = nil
        }

        let deltaComponent = (deltaPercent ?? 0) * 1.15
        let zComponent = (zScore ?? 0) * 7
        let slopeComponent = (slope ?? 0) * 4
        let volatilityPenalty = min(12, max(0, ((volatility ?? 18) - 18) * 0.45))
        let recoveryScore = Statistics.clamped(52 + deltaComponent + zComponent + slopeComponent - volatilityPenalty)
        let stressScore = Statistics.clamped(100 - recoveryScore)

        return HRVAnalysis(
            generatedAt: referenceDate,
            latestMilliseconds: latestSample?.milliseconds,
            latestDate: latestSample?.date,
            baseline7: baseline7,
            baseline28: baseline28,
            baseline90: baseline90,
            deltaPercent: deltaPercent,
            zScore: zScore,
            volatilityPercent: volatility,
            slopePerDay: slope,
            trend: trend,
            recoveryScore: recoveryScore,
            stressScore: stressScore,
            sampleCount: sortedSamples.count,
            dayCount: daily.count,
            percentile25: Statistics.percentile(sortedDailyValues, percentile: 0.25),
            median: Statistics.median(sortedDailyValues),
            percentile75: Statistics.percentile(sortedDailyValues, percentile: 0.75),
            consistencyPercent: consistency,
            baselineDeltaPoints: deltaPercent == nil ? nil : deltaComponent,
            zScorePoints: zScore == nil ? nil : zComponent,
            trendSlopePoints: slope == nil ? nil : slopeComponent,
            volatilityPenaltyPoints: volatility == nil ? nil : -volatilityPenalty
        )
    }

    public static func meanBaseline(from daily: [DailyHRV], days: Int, endingBefore date: Date, calendar: Calendar = .current) -> Double? {
        Statistics.mean(trailingValues(from: daily, days: days, endingBefore: date, calendar: calendar))
    }

    public static func trailingValues(from daily: [DailyHRV], days: Int, endingBefore date: Date, calendar: Calendar = .current) -> [Double] {
        guard let unnormalizedStart = calendar.date(byAdding: .day, value: -days, to: date) else { return [] }
        let start = calendar.startOfDay(for: unnormalizedStart)
        return daily.filter { $0.date >= start && $0.date < date }.map(\.preferredMean)
    }

    public static func insights(for analysis: HRVAnalysis, sleepHours: Double? = nil, restingHeartRate: Double? = nil, daily: [DailyHRV] = [], restingHeartRateSeries: [MetricPoint]? = nil, sleepNights: [SleepNight]? = nil, workoutMinutes7: Double? = nil, referenceDate: Date = Date(), calendar: Calendar = .current) -> [Insight] {
        var insights: [Insight] = []

        if let delta = analysis.deltaPercent {
            if delta >= 8 {
                insights.append(Insight(
                    title: "いつもより回復しています",
                    message: "最新のHRVはいつもの28日より\(Int(delta.rounded()))%高めです。通常の活動や質の高いトレーニングを行える可能性がありますが、体調が悪い日は数値より体感を優先してください。",
                    severity: .positive,
                    systemImage: "arrow.up.right.circle.fill"
                ))
            } else if delta <= -8 {
                insights.append(Insight(
                    title: "いつもより負荷が高めです",
                    message: "最新のHRVはいつもの28日より\(Int(abs(delta).rounded()))%低めです。今日は高強度を避け、散歩、ストレッチ、早めの就寝を優先するのがおすすめです。",
                    severity: .warning,
                    systemImage: "exclamationmark.triangle.fill"
                ))
            } else {
                let message: String
                if analysis.recoveryScore >= 70 {
                    message = "HRVはいつもの範囲ですが、回復スコアは高めです。通常の活動を行える可能性があります。体調が悪い日は数値より体感を優先してください。"
                } else {
                    message = "HRVはいつもの範囲にあります。活動は中強度までを目安にし、疲労感が強い日は無理をしないでください。"
                }
                insights.append(Insight(
                    title: "いつも通りの範囲です",
                    message: message,
                    severity: .neutral,
                    systemImage: "equal.circle.fill"
                ))
            }
        }

        if analysis.trend == .rising {
            insights.append(Insight(
                title: "14日トレンドは上向き",
                message: "継続的な回復習慣が数値に表れています。睡眠時間と起床時間を一定に保ち、急に負荷を上げすぎないようにしましょう。",
                severity: .positive,
                systemImage: "chart.line.uptrend.xyaxis"
            ))
        } else if analysis.trend == .falling {
            insights.append(Insight(
                title: "14日トレンドは下向き",
                message: "短期的な変動だけでなく継続的な低下が見られます。今日は高強度を避け、回復を優先するのがおすすめです。",
                severity: .attention,
                systemImage: "chart.line.downtrend.xyaxis"
            ))
        }

        if !daily.isEmpty {
            let measurement = measurementConsistency(daily: daily, withinDays: 14, endingAt: referenceDate, calendar: calendar)
            if measurement.mixedMeasurementModes {
                insights.append(Insight(
                    title: "測定時間が混在しています",
                    message: "直近14日では午前帯優先の日と全日平均の日が混在しています。短期的な上下は体調だけでなく測定条件の差を示している可能性があります。",
                    severity: .attention,
                    systemImage: "clock.circle"
                ))
            }

            let rhythm = weekdayWeekendComparison(daily: daily, endingAt: referenceDate, calendar: calendar)
            if rhythm.hasEnoughData, let delta = rhythm.deltaPercent, abs(delta) >= 8 {
                if delta <= -8 {
                    insights.append(Insight(
                        title: "週末のHRVは低め",
                        message: "直近28日では週末が平日より\(Int(abs(delta).rounded()))%低めです。週末の睡眠不足や活動量の変化と一緒に見ると原因を探しやすくなりますが、この差だけで因果は断定できません。",
                        severity: .attention,
                        systemImage: "calendar.circle"
                    ))
                } else {
                    insights.append(Insight(
                        title: "週末のHRVは高め",
                        message: "直近28日では週末が平日より\(Int(delta.rounded()))%高めです。平日の負荷や週末の回復習慣を振り返る手がかりになりますが、この差だけで因果は断定できません。",
                        severity: .neutral,
                        systemImage: "calendar.circle"
                    ))
                }
            }
        }

        if let quality = analysis.dataQualityScore, quality < 60 {
            insights.append(Insight(
                title: "データの信頼性が不足",
                message: "HRV記録日数または1日あたりの測定回数が少ないため、スコアのばらつきが大きくなる可能性があります。まずは継続記録を優先してください。",
                severity: .attention,
                systemImage: "exclamationmark.magnifyingglass"
            ))
        }

        if let sleepHours {
            if sleepHours < 6.5 {
                insights.append(Insight(
                    title: "睡眠が短めです",
                    message: "昨夜の睡眠は\(String(format: "%.1f", sleepHours))時間。HRV低下時は睡眠を最優先にすると回復しやすくなります。",
                    severity: .attention,
                    systemImage: "bed.double.fill"
                ))
            } else if sleepHours >= 7.5 {
                insights.append(Insight(
                    title: "十分な睡眠を確保",
                    message: "昨夜の睡眠は\(String(format: "%.1f", sleepHours))時間。安定した睡眠はHRVの土台になります。",
                    severity: .positive,
                    systemImage: "moon.stars.fill"
                ))
            }
        }

        if let restingHeartRate,
           let latest = analysis.latestMilliseconds,
           let delta = analysis.deltaPercent,
           let latestHRVDate = analysis.latestDate,
           restingHeartRate > 0,
           latest > 0 {
            let latestMetricDate = restingHeartRateSeries?.map(\.date).max()
            let elevation: Double?
            if let restingHeartRateSeries,
               let latestMetricDate,
               let baseline = dailyMeanMetricBaseline(from: restingHeartRateSeries, endingAt: latestMetricDate, calendar: calendar) {
                elevation = restingHeartRate - baseline
            } else {
                elevation = nil
            }
            let isElevated = elevation.map { value in value >= 3 } ?? (restingHeartRate >= 70)
            let measurementsShareDay = latestMetricDate.map { calendar.isDate($0, inSameDayAs: latestHRVDate) } ?? false
            let hrvIsFresh = referenceDate.timeIntervalSince(latestHRVDate) <= HRVSnapshot.measurementStalenessInterval
            let restingIsFresh = latestMetricDate.map { referenceDate.timeIntervalSince($0) <= HRVSnapshot.measurementStalenessInterval } ?? false
            if isElevated && measurementsShareDay && hrvIsFresh && restingIsFresh && analysis.recoveryScore < 50 && delta <= -5 {
                let comparison = elevation.map { "（14日平均比 " + ($0 >= 0 ? "+" : "") + $0.formatted(.number.precision(.fractionLength(0...1))) + " 拍/分）" } ?? ""
                insights.append(Insight(
                    title: "安静時心拍も高め",
                    message: "HRV低下と安静時心拍の高さ\(comparison)が重なっています。無理のない活動量に調整しましょう。",
                    severity: .warning,
                    systemImage: "heart.fill"
                ))
            }
        }

        let hasRecentSleepNights = sleepNights.flatMap { nights in
            nights.map(\.end).max().map { referenceDate.timeIntervalSince($0) <= 14 * 86_400 }
        } ?? false
        if hasRecentSleepNights, let sleepNights, let durationVariability = sleepDurationVariabilityHours(sleepNights: sleepNights), durationVariability >= 1.5 {
            insights.append(Insight(
                title: "睡眠時間のばらつきが大きめ",
                message: "直近7夜の睡眠時間ばらつきは約\(durationVariability.formatted(.number.precision(.fractionLength(1))))時間です。HRV低下時は睡眠量の波もあわせて確認しましょう。",
                severity: .attention,
                systemImage: "bed.double.circle.fill"
            ))
        }

        if hasRecentSleepNights, let sleepNights, let variability = bedtimeVariabilityMinutes(sleepNights: sleepNights, calendar: calendar), variability >= 90 {
            insights.append(Insight(
                title: "就寝時刻がばらついています",
                message: "直近7夜の就寝時刻のばらつきは約\(Int(variability.rounded()))分です。起床・就寝時間をそろえるとHRV比較が安定しやすくなります。",
                severity: .attention,
                systemImage: "moon.circle.fill"
            ))
        }

        let hasFreshHRVMeasurement = analysis.hasData && analysis.latestDate.map { referenceDate.timeIntervalSince($0) <= HRVSnapshot.measurementStalenessInterval } == true
        if hasFreshHRVMeasurement, let workoutMinutes7, workoutMinutes7.isFinite, workoutMinutes7 >= 300, analysis.recoveryScore < 50 {
            insights.append(Insight(
                title: "運動負荷と回復不足が重なっています",
                message: "直近7日の運動時間は\(workoutMinutes7.formatted(.number.precision(.fractionLength(0))))分で、回復スコアは低めです。今日は高強度を控え、睡眠と軽い活動を優先してください。この重なりだけで因果は断定できません。",
                severity: .attention,
                systemImage: "figure.run"
            ))
        }

        if let sleepCorrelation = analysis.sleepCorrelation, abs(sleepCorrelation) >= 0.35 {
            if sleepCorrelation > 0 {
                insights.append(Insight(
                    title: "睡眠とHRVに正の相関",
                    message: "記録期間内では睡眠時間が長い日ほどHRVが高い傾向があります。相関は因果関係の証明ではありませんが、睡眠優先の判断材料になります。",
                    severity: .positive,
                    systemImage: "bed.double.circle.fill"
                ))
            } else {
                insights.append(Insight(
                    title: "睡眠とHRVの相関を確認",
                    message: "睡眠時間とHRVの関係が通常想定と異なる可能性があります。測定日数、記録条件、体調や運動負荷もあわせて確認してください。",
                    severity: .neutral,
                    systemImage: "bed.double.circle"
                ))
            }
        }

        if let restingCorrelation = analysis.restingHeartRateCorrelation, restingCorrelation <= -0.35 {
            insights.append(Insight(
                title: "安静時心拍とHRVは逆の動き",
                message: "安静時心拍が低い日ほどHRVが高い傾向です。回復状態を見る補助指標として一貫性があります。",
                severity: .positive,
                systemImage: "heart.circle.fill"
            ))
        }

        if insights.isEmpty {
            insights.append(Insight(
                title: "データを蓄積中",
                message: "Apple WatchがHRVを記録すると、ベースライン、変動、睡眠との関係をここに表示します。",
                severity: .neutral,
                systemImage: "waveform.path.ecg"
            ))
        }

        let prioritized = insights.enumerated().sorted { lhs, rhs in
            let leftRank = insightSeverityRank(lhs.element.severity)
            let rightRank = insightSeverityRank(rhs.element.severity)
            return leftRank == rightRank ? lhs.offset < rhs.offset : leftRank < rightRank
        }
        return Array(prioritized.prefix(5).map { $0.element })
    }

    private static func insightSeverityRank(_ severity: Insight.Severity) -> Int {
        switch severity {
        case .warning: return 0
        case .attention: return 1
        case .positive: return 2
        case .neutral: return 3
        }
    }

    public static func makeSnapshot(
        samples: [HRVSample],
        restingHeartRate: Double? = nil,
        respiratoryRate: Double? = nil,
        respiratoryRateRecordedAt: Date? = nil,
        sleepHours: Double? = nil,
        mindfulMinutes: Double? = nil,
        workoutMinutes7: Double? = nil,
        restingHeartRateSeries: [MetricPoint]? = nil,
        sleepNights: [SleepNight]? = nil,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> HRVSnapshot {
        var analysis = analyse(samples: samples, referenceDate: referenceDate, calendar: calendar)
        let daily = dailyAggregates(from: samples, calendar: calendar)
        let validSamples = samples
            .filter { $0.milliseconds.isFinite && $0.milliseconds > 0 }
            .sorted { $0.date < $1.date }

        if let sleepNights {
            analysis.sleepCorrelation = sleepCorrelation(daily: daily, sleepNights: sleepNights, calendar: calendar)
        }

        if let restingHeartRateSeries {
            analysis.restingHeartRateCorrelation = restingHeartRateCorrelation(daily: daily, series: restingHeartRateSeries, calendar: calendar)
        }

        let quality = assessDataQuality(daily: daily, referenceDate: referenceDate, calendar: calendar)
        analysis.dataQualityScore = quality.score
        analysis.dataQualityReasons = quality.reasons
        analysis.dataCoveragePoints = quality.coverage
        analysis.dataFrequencyPoints = quality.frequency
        analysis.dataRecencyPoints = quality.recency

        return HRVSnapshot(
            generatedAt: referenceDate,
            analysis: analysis,
            daily: daily,
            samples: validSamples,
            restingHeartRate: restingHeartRate,
            respiratoryRate: respiratoryRate,
            respiratoryRateRecordedAt: respiratoryRateRecordedAt,
            sleepHours: sleepHours,
            mindfulMinutes: mindfulMinutes,
            workoutMinutes7: workoutMinutes7,
            restingHeartRateSeries: restingHeartRateSeries,
            sleepNights: sleepNights,
            aggregationTimeZoneIdentifier: calendar.timeZone.identifier,
            insights: insights(for: analysis, sleepHours: sleepHours, restingHeartRate: restingHeartRate, daily: daily, restingHeartRateSeries: restingHeartRateSeries, sleepNights: sleepNights, workoutMinutes7: workoutMinutes7, referenceDate: referenceDate, calendar: calendar)
        )
    }

    public static func sleepCorrelation(daily: [DailyHRV], sleepNights: [SleepNight], calendar: Calendar = .current) -> Double? {
        let pairs = alignedPairs(
            daily: daily,
            values: validSleepNights(sleepNights).map { (date: $0.end, value: $0.hours) },
            calendar: calendar
        )
        return Statistics.pearson(pairs.map { $0.hrv }, pairs.map { $0.metric })
    }

    public static func restingHeartRateCorrelation(daily: [DailyHRV], series: [MetricPoint], calendar: Calendar = .current) -> Double? {
        let pairs = alignedPairs(
            daily: daily,
            values: series.compactMap { $0.value.isFinite && $0.value > 0 ? (date: $0.date, value: $0.value) : nil },
            calendar: calendar
        )
        return Statistics.pearson(pairs.map { $0.hrv }, pairs.map { $0.metric })
    }

    private static func alignedPairs(daily: [DailyHRV], values: [(date: Date, value: Double)], calendar: Calendar) -> [(hrv: Double, metric: Double)] {
        var valuesByDay: [Date: [Double]] = [:]
        for item in values {
            valuesByDay[calendar.startOfDay(for: item.date), default: []].append(item.value)
        }
        return daily.compactMap { day in
            guard let metricValues = valuesByDay[day.date], let metric = Statistics.mean(metricValues) else { return nil }
            return (hrv: day.preferredMean, metric: metric)
        }
    }

    private static func assessDataQuality(daily: [DailyHRV], referenceDate: Date, calendar: Calendar) -> (score: Double, reasons: [String], coverage: Double, frequency: Double, recency: Double) {
        guard !daily.isEmpty else {
            return (0, ["HRV記録がありません"], 0, 0, 0)
        }

        var reasons: [String] = []
        let recentDaily = windowedDaily(daily, withinDays: 28, endingAt: referenceDate, calendar: calendar)
        let coverageScore = min(Double(recentDaily.count) / 28, 1) * 45
        if recentDaily.count < 14 {
            reasons.append("直近28日の記録日数が14日未満です")
        }

        let recentSampleCount = recentDaily.reduce(0) { $0 + $1.sampleCount }
        let averageSamples = Double(recentSampleCount) / Double(max(1, recentDaily.count))
        let frequencyScore = min(averageSamples / 2, 1) * 25
        if averageSamples < 2 {
            reasons.append("1日あたりのHRV測定回数が少なめです")
        }

        let latestDay = daily.last?.date ?? referenceDate
        let daysSinceLatest = calendar.dateComponents([.day], from: latestDay, to: calendar.startOfDay(for: referenceDate)).day ?? 0
        let recencyScore: Double
        switch daysSinceLatest {
        case 0: recencyScore = 30
        case 1: recencyScore = 22
        case 2: recencyScore = 12
        default: recencyScore = 0
        }
        if daysSinceLatest > 1 {
            reasons.append("最新記録が\(daysSinceLatest)日前です")
        }

        return (Statistics.clamped(coverageScore + frequencyScore + recencyScore), reasons, coverageScore, frequencyScore, recencyScore)
    }
}
