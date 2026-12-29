import SwiftUI
import HRVTrackerCore

public struct BaselineMaturityCard: View {
    public let maturity: BaselineMaturity
    public let compact: Bool

    public init(maturity: BaselineMaturity, compact: Bool = false) {
        self.maturity = maturity
        self.compact = compact
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 11) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: stageIcon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(stageTint)
                    .frame(width: 32, height: 32)
                    .background(stageTint.opacity(0.13), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(maturity.stage.displayName)
                        .font(.subheadline.weight(.bold))
                    Text("28日ベースライン")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(maturity.countText)
                    .font(.subheadline.monospacedDigit().weight(.bold))
                    .foregroundStyle(stageTint)
            }
            ProgressView(value: maturity.progress)
                .tint(stageTint)
            if !compact {
                milestoneRow
            }
            Text(maturity.detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Label("次にすること: \(maturity.nextAction)", systemImage: "arrow.right.circle.fill")
                .font(.caption.weight(.medium))
                .foregroundStyle(stageTint)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .contain)
    }

    private var milestoneRow: some View {
        HStack(spacing: 7) {
            MilestoneDot(label: "開始", target: 1, maturity: maturity)
            MilestoneConnector(active: maturity.completedDayCount >= 7)
            MilestoneDot(label: "7日", target: 7, maturity: maturity)
            MilestoneConnector(active: maturity.completedDayCount >= 14)
            MilestoneDot(label: "14日", target: 14, maturity: maturity)
            MilestoneConnector(active: maturity.completedDayCount >= maturity.targetDayCount)
            MilestoneDot(label: "\(maturity.targetDayCount)日", target: maturity.targetDayCount, maturity: maturity)
        }
        .accessibilityHidden(true)
    }

    private var stageTint: Color {
        switch maturity.stage {
        case .starting: return HRVTheme.cyan
        case .firstWeek: return HRVTheme.violet
        case .earlyComparison: return HRVTheme.amber
        case .strengthening: return HRVTheme.mint
        case .established: return HRVTheme.mint
        }
    }

    private var stageIcon: String {
        switch maturity.stage {
        case .starting: return "play.circle.fill"
        case .firstWeek: return "leaf.fill"
        case .earlyComparison: return "chart.line.uptrend.xyaxis"
        case .strengthening: return "slider.horizontal.3"
        case .established: return "checkmark.seal.fill"
        }
    }
}

private struct MilestoneDot: View {
    let label: String
    let target: Int
    let maturity: BaselineMaturity

    var body: some View {
        VStack(spacing: 3) {
            Circle()
                .fill(isReached ? HRVTheme.mint : Color.primary.opacity(0.14))
                .frame(width: 18, height: 18)
                .overlay {
                    if isReached {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(HRVTheme.onAccent)
                    }
                }
            Text(label)
                .font(.caption2)
                .foregroundStyle(isReached ? HRVTheme.mint : Color.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var isReached: Bool {
        maturity.completedDayCount >= target
    }
}

private struct MilestoneConnector: View {
    let active: Bool

    var body: some View {
        Capsule()
            .fill(active ? HRVTheme.mint.opacity(0.75) : Color.primary.opacity(0.12))
            .frame(width: 20, height: 3)
            .padding(.bottom, 14)
    }
}
