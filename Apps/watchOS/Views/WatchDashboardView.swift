import SwiftUI
import HRVTrackerCore
import HRVTrackerUI

struct WatchDashboardView: View {
    @EnvironmentObject private var model: WatchViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 13) {
                if model.snapshot.analysis.hasData {
                    ScoreRing(
                        score: model.snapshot.analysis.recoveryScore,
                        title: "回復",
                        subtitle: model.snapshot.analysis.recoveryBand.displayName,
                        size: 128
                    )
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "waveform.path.ecg")
                            .font(.title)
                            .foregroundStyle(HRVTheme.mint)
                        Text("HRV待ち")
                            .font(.headline)
                        Text("記録後にスコアを表示")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(height: 128)
                }
                VStack(spacing: 5) {
                    Text(HRVFormatting.milliseconds(model.snapshot.analysis.latestMilliseconds))
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle(HRVTheme.mint)
                    Text("最新HRV・28日差 \(HRVFormatting.percent(model.snapshot.analysis.deltaPercent))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                HStack(spacing: 7) {
                    WatchPill(title: "睡眠", value: model.snapshot.sleepHours.map { $0.formatted(.number.precision(.fractionLength(1))) + "h" } ?? "—")
                    WatchPill(title: "安静時", value: model.snapshot.restingHeartRate.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "—")
                }
                Button {
                    Task { await model.requestAccessAndRefresh() }
                } label: {
                    Label(model.isRefreshing ? "更新中" : "更新", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(HRVTheme.mint)
                .disabled(model.isRefreshing)
            }
            .padding(.horizontal, 4)
        }
    }
}

private struct WatchPill: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.caption.monospacedDigit().weight(.bold))
            Text(title)
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
