import SwiftUI
import HRVTrackerCore

public struct ScoreRing: View {
    @ScaledMetric private var accessibilityTextScale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    public var score: Double
    public var title: String
    public var subtitle: String
    public var size: CGFloat

    public init(score: Double, title: String = "回復スコア", subtitle: String = "", size: CGFloat = 178) {
        self.score = score
        self.title = title
        self.subtitle = subtitle
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(HRVTheme.scoreColor(score).opacity(0.12))
                .blur(radius: size * 0.08)
            if reduceTransparency {
                Circle()
                    .fill(HRVTheme.solidCardBackground)
                    .padding(size * 0.095)
            } else {
                Circle()
                    .fill(.ultraThinMaterial)
                    .padding(size * 0.095)
            }
            Circle()
                .stroke(Color.primary.opacity(increaseContrast ? 0.24 : 0.12), lineWidth: size * 0.075)
            Circle()
                .strokeBorder(increaseContrast ? Color.primary.opacity(0.38) : Color.white.opacity(0.20), lineWidth: increaseContrast ? 1.4 : 1)
                .padding(size * 0.018)
            Circle()
                .trim(from: 0, to: max(0.02, min(score / 100, 1)))
                .stroke(
                    AngularGradient(
                        colors: [HRVTheme.scoreColor(score), HRVTheme.cyan, HRVTheme.scoreColor(score)],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: size * 0.075, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: HRVTheme.scoreColor(score).opacity(0.35), radius: 12)
            VStack(spacing: 4) {
                scoreText
                Text(title)
                    .font(.system(size: size * 0.075 * typeScale, weight: .semibold))
                    .foregroundStyle(increaseContrast ? Color.primary : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: size * 0.065 * typeScale, weight: .medium))
                        .foregroundStyle(increaseContrast ? Color.primary : Color.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, size * 0.12)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
        .accessibilityHint("100点満点で、高いほど回復している目安です")
    }

    private var baseScoreText: some View {
        Text(HRVFormatting.score(score))
            .font(.system(size: size * 0.29 * typeScale, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(HRVTheme.scoreColor(score))
            .lineLimit(1)
            .minimumScaleFactor(0.62)
    }

    @ViewBuilder private var scoreText: some View {
        if reduceMotion {
            baseScoreText
        } else {
            baseScoreText.contentTransition(.numericText())
        }
    }

    private var typeScale: CGFloat {
        min(max(accessibilityTextScale, 0.9), 1.2)
    }

    private var increaseContrast: Bool {
        colorSchemeContrast == .increased
    }

    private var accessibilityDescription: String {
        let spokenTitle = title.isEmpty ? "回復スコア" : title
        let base = "\(spokenTitle)、\(HRVFormatting.score(score))点"
        let band = "状態は" + RecoveryBand(score: score).displayName
        return subtitle.isEmpty ? "\(base)、\(band)" : "\(base)、\(band)、\(subtitle)"
    }
}

#Preview {
    ScoreRing(score: 82, subtitle: "準備OK")
        .padding()
        .background(Color.black)
}
