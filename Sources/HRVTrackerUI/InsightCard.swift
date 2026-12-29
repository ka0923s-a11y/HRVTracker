import SwiftUI
import HRVTrackerCore

public struct InsightCard: View {
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    public var insight: Insight
    public var compact: Bool

    public init(insight: Insight, compact: Bool = false) {
        self.insight = insight
        self.compact = compact
    }

    public var body: some View {
        HStack(alignment: .top, spacing: compact ? 10 : 14) {
            PremiumIconBadge(
                systemImage: insight.systemImage,
                tint: HRVTheme.severityColor(insight.severity),
                size: compact ? 28 : 36
            )
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(insight.title)
                        .font(compact ? .subheadline.weight(.semibold) : .headline)
                    Text(severityText)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(HRVTheme.severityColor(insight.severity))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(HRVTheme.severityColor(insight.severity).opacity(0.13), in: Capsule())
                }
                Text(insight.message)
                    .font(compact ? .caption : .subheadline)
                    .foregroundStyle(increaseContrast ? Color.primary : Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .premiumCard(padding: compact ? 12 : 16, accent: HRVTheme.severityColor(insight.severity))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(severityText + "、" + insight.title)
        .accessibilityValue(insight.message)
    }
    private var increaseContrast: Bool {
        colorSchemeContrast == .increased
    }

    private var severityText: String {
        switch insight.severity {
        case .positive: return "良い変化"
        case .neutral: return "通常"
        case .attention: return "注意"
        case .warning: return "警告"
        }
    }
}

#Preview {
    InsightCard(insight: SampleData.snapshot.insights.first!)
        .padding()
        .background(Color.black)
}
