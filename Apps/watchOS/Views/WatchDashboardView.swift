import SwiftUI
import HRVTrackerCore
import HRVTrackerUI

struct WatchDashboardView: View {
    @EnvironmentObject private var model: WatchViewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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
                        if model.isRefreshing {
                            ProgressView()
                                .tint(HRVTheme.mint)
                            Text("確認中")
                                .font(.headline)
                            Text("HealthKitを読み込んでいます")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        } else {
                            Image(systemName: "waveform.path.ecg")
                                .font(.title)
                                .foregroundStyle(HRVTheme.mint)
                            Text("HRV待ち")
                                .font(.headline)
                            Text("記録後にスコアを表示")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(height: 128)
                }
                if model.snapshot.analysis.hasData {
                    VStack(spacing: 5) {
                        Text(HRVFormatting.milliseconds(model.snapshot.analysis.latestMilliseconds))
                            .font(.system(.title2, design: .rounded, weight: .bold))
                            .foregroundStyle(HRVTheme.mint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                        Text("最新HRV・28日差 \(HRVFormatting.percent(model.snapshot.analysis.deltaPercent))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                if model.snapshot.analysis.hasData && !baselineMaturity.isComplete {
                    Text("\(baselineMaturity.countText)・\(baselineMaturity.stage.displayName)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(HRVTheme.cyan)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(HRVTheme.cyan.opacity(0.14), in: Capsule())
                }
                if model.snapshot.analysis.hasData {
                    Text(latestMeasurementIsStale ? "HRV記録が古い可能性" : "更新 \(HRVFormatting.compactDate(model.snapshot.generatedAt))")
                        .font(.caption2)
                        .foregroundStyle(latestMeasurementIsStale ? HRVTheme.amber : Color.secondary)
                }
                if dynamicTypeSize >= .xLarge {
                    VStack(spacing: 7) {
                        sleepPill
                        restingHeartRatePill
                    }
                } else {
                    HStack(spacing: 7) {
                        sleepPill
                        restingHeartRatePill
                    }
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

    private var sleepPill: some View {
        WatchPill(title: "睡眠", value: model.snapshot.sleepHours.map { $0.formatted(.number.precision(.fractionLength(1))) + "時間" } ?? "—")
    }

    private var restingHeartRatePill: some View {
        WatchPill(title: "安静時", value: model.snapshot.restingHeartRate.map { $0.formatted(.number.precision(.fractionLength(0))) + " 拍/分" } ?? "—")
    }

    private var baselineMaturity: BaselineMaturity {
        AnalyticsEngine.baselineMaturity(daily: model.snapshot.daily, endingAt: model.snapshot.generatedAt)
    }

    private var latestMeasurementIsStale: Bool {
        model.snapshot.latestMeasurementIsStale
    }
}

private struct WatchPill: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.caption.monospacedDigit().weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .compactCard(padding: 7)
    }
}
