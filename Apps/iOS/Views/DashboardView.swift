import SwiftUI
import HRVTrackerCore
import HRVTrackerUI

struct DashboardView: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    heroSection
                    quickMetrics
                    trendSection
                    insightPreview
                    actionSection
                }
                .padding(.horizontal)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(Color.clear)
            .navigationTitle("今日のコンディション")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await model.refresh() }
                    } label: {
                        if model.isRefreshing {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                    .accessibilityLabel("最新データに更新")
                }
            }
            .refreshable { await model.refresh() }
        }
    }

    private var heroSection: some View {
        VStack(spacing: 16) {
            if model.snapshot.analysis.hasData {
                ScoreRing(
                    score: model.snapshot.analysis.recoveryScore,
                    subtitle: model.snapshot.analysis.recoveryBand.displayName,
                    size: 198
                )
                if model.usesDemoData {
                    Label("デモデータを表示中", systemImage: "eye.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(HRVTheme.amber)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(HRVTheme.amber.opacity(0.14), in: Capsule())
                }
                Text(model.snapshot.analysis.recoveryBand.guidance)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                HStack(spacing: 8) {
                    Label(model.snapshot.analysis.trend.displayName, systemImage: trendIcon)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(HRVTheme.cyan.opacity(0.13), in: Capsule())
                    Label("更新 \(HRVFormatting.compactDate(model.snapshot.generatedAt))", systemImage: "clock")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if model.snapshot.analysis.latestDate != nil {
                        Label(latestMeasurementText, systemImage: latestMeasurementIsStale ? "exclamationmark.clock" : "waveform.path.ecg")
                            .font(.caption)
                            .foregroundStyle(latestMeasurementIsStale ? HRVTheme.amber : Color.secondary)
                    }
                }
            } else {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 48, weight: .semibold))
                    .foregroundStyle(HRVTheme.mint)
                Text("HRVデータを待っています")
                    .font(.title3.weight(.bold))
                Text("Apple WatchがHRVを記録すると、回復スコアとガイダンスを表示します。それまでは数値による判断を行いません。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("HealthKitに接続して更新") {
                    Task { await model.requestAccessAndRefresh() }
                }
                .buttonStyle(.borderedProminent)
                .tint(HRVTheme.mint)
            }
        }
        .frame(maxWidth: .infinity)
        .premiumCard(padding: 20)
    }

    private var quickMetrics: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            MetricCard(
                title: "最新HRV",
                value: HRVFormatting.milliseconds(model.snapshot.analysis.latestMilliseconds),
                detail: "28日差 \(HRVFormatting.percent(model.snapshot.analysis.deltaPercent))",
                systemImage: "waveform.path.ecg",
                tint: HRVTheme.mint
            )
            MetricCard(
                title: "睡眠",
                value: HRVFormatting.hours(model.snapshot.sleepHours),
                detail: "昨夜の推定睡眠時間",
                systemImage: "bed.double.fill",
                tint: HRVTheme.violet
            )
            MetricCard(
                title: "安静時心拍",
                value: model.snapshot.restingHeartRate.map { $0.formatted(.number.precision(.fractionLength(0))) + " bpm" } ?? "—",
                detail: "直近14日の最新値",
                systemImage: "heart.fill",
                tint: HRVTheme.rose
            )
            MetricCard(
                title: "ストレス指標",
                value: model.snapshot.analysis.hasData ? HRVFormatting.score(model.snapshot.analysis.stressScore) : "—",
                detail: "低いほど余裕があります",
                systemImage: "brain.head.profile",
                tint: HRVTheme.amber
            )
        }
    }

    private var trendSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("HRVトレンド", systemImage: "chart.line.uptrend.xyaxis")
                    .font(.headline)
                Spacer()
                Text("\(model.snapshot.daily.count)日分")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HRVTrendChart(
                daily: AnalyticsEngine.windowedDaily(model.snapshot.daily, withinDays: 30),
                baseline: model.snapshot.analysis.baseline28,
                height: 210
            )
        }
        .premiumCard()
    }

    private var insightPreview: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("今日の重要ポイント", systemImage: "sparkles")
                .font(.headline)
            if let insight = model.snapshot.insights.first {
                InsightCard(insight: insight, compact: true)
            }
        }
    }

    private var actionSection: some View {
        VStack(spacing: 10) {
            ShareLink(item: ExportService.analysisMarkdown(snapshot: model.snapshot, isDemoData: model.usesDemoData)) {
                Label("詳細レポートを共有", systemImage: "square.and.arrow.up")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(HRVTheme.cyan.opacity(0.16), in: RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            Text("数値は医療診断ではありません。体調に異常を感じた場合は医療専門家に相談してください。")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var latestMeasurementText: String {
        guard let date = model.snapshot.analysis.latestDate else { return "HRV未記録" }
        let relative = date.formatted(.relative(presentation: .named))
        return latestMeasurementIsStale ? "HRV記録が古い可能性・\(relative)" : "最新HRV・\(relative)"
    }

    private var latestMeasurementIsStale: Bool {
        guard let date = model.snapshot.analysis.latestDate else { return false }
        return Date().timeIntervalSince(date) > 36 * 3_600
    }

    private var trendIcon: String {
        switch model.snapshot.analysis.trend {
        case .rising: return "arrow.up.right"
        case .stable: return "arrow.right"
        case .insufficient: return "clock"
        case .falling: return "arrow.down.right"
        }
    }
}
