import SwiftUI
import HRVTrackerCore

public struct ScoreRing: View {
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
                .stroke(Color.white.opacity(0.12), lineWidth: size * 0.075)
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
                Text(HRVFormatting.score(score))
                    .font(.system(size: size * 0.29, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(HRVTheme.scoreColor(score))
                    .contentTransition(.numericText())
                Text(title)
                    .font(.system(size: size * 0.075, weight: .semibold))
                    .foregroundStyle(.secondary)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: size * 0.065, weight: .medium))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, size * 0.12)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title)、\(HRVFormatting.score(score))点")
    }
}

#Preview {
    ScoreRing(score: 82, subtitle: "準備OK")
        .padding()
        .background(Color.black)
}
