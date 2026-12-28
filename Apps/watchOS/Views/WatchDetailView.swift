import SwiftUI
import HRVTrackerCore
import HRVTrackerUI

struct WatchDetailView: View {
    @EnvironmentObject private var model: WatchViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("詳細")
                    .font(.headline)

                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("データ信頼性")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Text(HRVFormatting.percent(model.snapshot.analysis.dataQualityScore, signed: false))
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundStyle(qualityColor)
                    }
                    ProgressView(value: (model.snapshot.analysis.dataQualityScore ?? 0) / 100)
                        .tint(qualityColor)
                }
                .padding(10)
                .background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))

                VStack(spacing: 7) {
                    DetailLine(title: "睡眠相関", value: correlation(model.snapshot.analysis.sleepCorrelation))
                    DetailLine(title: "心拍相関", value: correlation(model.snapshot.analysis.restingHeartRateCorrelation))
                    DetailLine(title: "運動/7日", value: model.snapshot.workoutMinutes7.map { $0.formatted(.number.precision(.fractionLength(0))) + "分" } ?? "—")
                    DetailLine(title: "呼吸数", value: model.snapshot.respiratoryRate.map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "—")
                }
                .padding(10)
                .background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))

                if let reason = model.snapshot.analysis.dataQualityReasons?.first {
                    Label(reason, systemImage: "exclamationmark.circle")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private var qualityColor: Color {
        let score = model.snapshot.analysis.dataQualityScore ?? 0
        if score >= 75 { return HRVTheme.mint }
        if score >= 55 { return HRVTheme.amber }
        return HRVTheme.rose
    }

    private func correlation(_ value: Double?) -> String {
        value?.formatted(.number.precision(.fractionLength(2))) ?? "—"
    }
}

private struct DetailLine: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.monospacedDigit().weight(.semibold))
        }
    }
}
