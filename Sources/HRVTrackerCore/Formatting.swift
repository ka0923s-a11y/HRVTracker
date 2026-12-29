import Foundation

public enum HRVFormatting {
    public static func milliseconds(_ value: Double?, maximumFractionDigits: Int = 0) -> String {
        guard let value else { return "—" }
        return value.formatted(.number.precision(.fractionLength(0...maximumFractionDigits))) + " ミリ秒"
    }

    public static func percent(_ value: Double?, signed: Bool = true) -> String {
        guard let value else { return "—" }
        let number = value.formatted(.number.precision(.fractionLength(0...1)))
        if signed && value > 0 { return "+" + number + "%" }
        return number + "%"
    }

    public static func score(_ value: Double?) -> String {
        guard let value else { return "—" }
        return value.formatted(.number.precision(.fractionLength(0)))
    }

    public static func hours(_ value: Double?) -> String {
        guard let value else { return "—" }
        return value.formatted(.number.precision(.fractionLength(1))) + " 時間"
    }

    public static func compactDate(_ date: Date?) -> String {
        guard let date else { return "—" }
        return date.formatted(date: .abbreviated, time: .shortened)
    }

    public static func dayDate(_ date: Date?) -> String {
        guard let date else { return "—" }
        return date.formatted(date: .abbreviated, time: .omitted)
    }
}
