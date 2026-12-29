import SwiftUI

public struct MetricCard: View {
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
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .labelStyle(.titleAndIcon)
            Text(value)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .monospacedDigit()
                .minimumScaleFactor(0.7)
            if !detail.isEmpty {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .compactCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(accessibilityValue)
    }
    private var accessibilityValue: String {
        let spokenValue = value
            .replacingOccurrences(of: " ms", with: "ミリ秒")
            .replacingOccurrences(of: " bpm", with: "拍/分")
        return detail.isEmpty ? spokenValue : spokenValue + "、" + detail
    }
}

#Preview {
    MetricCard(title: "最新HRV", value: "62 ms", detail: "ベースライン +5%", systemImage: "waveform.path.ecg", tint: .mint)
        .padding()
}
