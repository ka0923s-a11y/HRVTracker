import Foundation

public enum Statistics {
    public static func mean(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    public static func standardDeviation(_ values: [Double]) -> Double? {
        guard values.count > 1, let mean = mean(values) else { return nil }
        let variance = values.reduce(0) { $0 + pow($1 - mean, 2) } / Double(values.count - 1)
        return sqrt(variance)
    }

    public static func median(_ values: [Double]) -> Double? {
        percentile(values, percentile: 0.5)
    }

    public static func percentile(_ values: [Double], percentile: Double) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let rank = max(0, min(Double(sorted.count - 1), percentile * Double(sorted.count - 1)))
        let lower = Int(floor(rank))
        let upper = Int(ceil(rank))
        if lower == upper { return sorted[lower] }
        let weight = rank - Double(lower)
        return sorted[lower] * (1 - weight) + sorted[upper] * weight
    }

    public static func linearSlope(points: [(x: Double, y: Double)]) -> Double? {
        guard points.count > 1 else { return nil }
        let xs = points.map { $0.x }
        let ys = points.map { $0.y }
        guard let meanX = mean(xs), let meanY = mean(ys) else { return nil }
        let denominator = points.reduce(0) { $0 + pow($1.x - meanX, 2) }
        guard denominator != 0 else { return nil }
        let numerator = points.reduce(0) { $0 + ($1.x - meanX) * ($1.y - meanY) }
        return numerator / denominator
    }

    public static func pearson(_ xs: [Double], _ ys: [Double]) -> Double? {
        guard xs.count == ys.count, xs.count > 2,
              let meanX = mean(xs), let meanY = mean(ys) else { return nil }
        var numerator = 0.0
        var xDenominator = 0.0
        var yDenominator = 0.0
        for index in xs.indices {
            let xDelta = xs[index] - meanX
            let yDelta = ys[index] - meanY
            numerator += xDelta * yDelta
            xDenominator += xDelta * xDelta
            yDenominator += yDelta * yDelta
        }
        let denominator = sqrt(xDenominator * yDenominator)
        guard denominator != 0 else { return nil }
        return numerator / denominator
    }


    public static func mergedDuration(_ intervals: [SleepInterval]) -> TimeInterval {
        mergedDuration(intervals.map { (start: $0.start, end: $0.end) })
    }

    public static func mergedDuration(_ intervals: [(start: Date, end: Date)]) -> TimeInterval {
        let sortedIntervals = intervals
            .filter { $0.end > $0.start }
            .sorted { $0.start < $1.start }
        guard var current = sortedIntervals.first else { return 0 }

        var total = 0.0
        for interval in sortedIntervals.dropFirst() {
            if interval.start <= current.end {
                current.end = max(current.end, interval.end)
            } else {
                total += current.end.timeIntervalSince(current.start)
                current = interval
            }
        }
        total += current.end.timeIntervalSince(current.start)
        return total
    }

    public static func clamped(_ value: Double, lower: Double = 0, upper: Double = 100) -> Double {
        min(upper, max(lower, value))
    }
}
