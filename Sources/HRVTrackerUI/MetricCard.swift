import SwiftUI

public struct MetricCard: View {
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    public var title: String
    public var value: String
    public var detail: String
    public var systemImage: String
    public var tint: Color

    public init(title: String, value: String, detail: String = "", systemImage: String, tint: Color) {
        self.title = title
        self.value = value
        self.detail = detail
        self.systemImage = systemImage
        self.tint = tint
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 9) {
                PremiumIconBadge(systemImage: systemImage, tint: tint, size: 30)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(increaseContrast ? Color.primary : Color.secondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
            }
            Text(value)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
            if !detail.isEmpty {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(increaseContrast ? Color.primary : Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .compactCard(accent: tint)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(accessibilityValue)
    }
    private var increaseContrast: Bool {
        colorSchemeContrast == .increased
    }

    private var accessibilityValue: String {
        let spokenValue = value
            .replacingOccurrences(of: " ms", with: "ミリ秒")
            .replacingOccurrences(of: " bpm", with: "拍/分")
        return detail.isEmpty ? spokenValue : spokenValue + "、" + detail
    }
}

#Preview {
    MetricCard(title: "最新HRV", value: "62 ミリ秒", detail: "ベースライン +5%", systemImage: "waveform.path.ecg", tint: .mint)
        .padding()
}
