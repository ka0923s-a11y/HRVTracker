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
                if model.snapshot.analysis.hasData && baselineRecordCount < 28 {
                    Text("\(baselineRecordCount)/28日・暫定")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(HRVTheme.cyan)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(HRVTheme.cyan.opacity(0.14), in: Capsule())
                }
                if model.snapshot.analysis.hasData {
                    Text(latestMeasurementIsStale ? "HRV記録が古い可能性" : "更新 \(HRVFormatting.compactDate(model.snapshot.generatedAt))")
                        .font(.caption2)
                        .foregroundStyle(latestMeasurementIsStale ? HRVTheme.amber : Color.secondary)
                }
                HStack(spacing: 7) {
                    WatchPill(title: "睡眠", value: model.snapshot.sleepHours.map { $0.formatted(.number.precision(.fractionLength(1))) + "時間" } ?? "—")
                    WatchPill(title: "安静時", value: model.snapshot.restingHeartRate.map { $0.formatted(.number.precision(.fractionLength(0))) + " 拍/分" } ?? "—")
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

    private var baselineRecordCount: Int {
        AnalyticsEngine.baselineRecordCount(daily: model.snapshot.daily, endingAt: model.snapshot.generatedAt)
    }

    private var latestMeasurementIsStale: Bool {
        guard let date = model.snapshot.analysis.latestDate else { return false }
        return Date().timeIntervalSince(date) > 36 * 3_600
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
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .compactCard(padding: 7)
    }
}
