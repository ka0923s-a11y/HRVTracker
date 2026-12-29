import Foundation

public enum BaselineMaturityStage: String, Codable, Hashable, Sendable {
    case starting
    case firstWeek
    case earlyComparison
    case strengthening
    case established

    public var displayName: String {
        switch self {
        case .starting: return "計測を始める"
        case .firstWeek: return "最初の1週間"
        case .earlyComparison: return "初期比較の開始"
        case .strengthening: return "精度を高める期間"
        case .established: return "個人ベースライン完成"
        }
    }
}

public struct BaselineMaturity: Codable, Hashable, Sendable {
    public var completedDayCount: Int
    public var targetDayCount: Int
    public var progress: Double
    public var stage: BaselineMaturityStage
    /// Minimum calendar days until completion, assuming every day from today onward is recorded.
    public var daysRemaining: Int
    public var detail: String
    public var nextAction: String

    public init(completedDayCount: Int, targetDayCount: Int, progress: Double, stage: BaselineMaturityStage, daysRemaining: Int, detail: String, nextAction: String) {
        self.completedDayCount = completedDayCount
        self.targetDayCount = targetDayCount
        self.progress = progress
        self.stage = stage
        self.daysRemaining = daysRemaining
        self.detail = detail
        self.nextAction = nextAction
    }

    public var countText: String {
        "\(completedDayCount)/\(targetDayCount)日"
    }

    public var isComplete: Bool {
        completedDayCount >= targetDayCount
    }
}
