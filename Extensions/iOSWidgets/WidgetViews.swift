import SwiftUI
import AppIntents
import HRVTrackerCore
import HRVTrackerUI

struct Sparkline: View {
    let values: [Double]
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            let normalized = normalizedValues
            Path { path in
                guard normalized.count > 1 else { return }
                let stepX = proxy.size.width / CGFloat(normalized.count - 1)
                for (index, value) in normalized.enumerated() {
                    let x = CGFloat(index) * stepX
                    let y = proxy.size.height * (1 - value)
                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }
            .stroke(tint, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }
    }

    private var normalizedValues: [CGFloat] {
        guard let minValue = values.min(), let maxValue = values.max(), maxValue > minValue else {
            return values.map { _ in 0.5 }
        }
        return values.map { CGFloat(($0 - minValue) / (maxValue - minValue)) }
    }
}

struct RecoveryWidgetView: View {
    let entry: HRVWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("回復", systemImage: "heart.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(HRVTheme.mint)
            Spacer(minLength: 0)
            HStack(alignment: .center) {
                if entry.snapshot.analysis.hasData {
                    ScoreRing(score: entry.snapshot.analysis.recoveryScore, title: "", size: 88)
                } else {
                    VStack(spacing: 2) {
                        Text("—").font(.system(.largeTitle, design: .rounded, weight: .bold))
                        Text("データ待ち").font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(width: 88, height: 88)
                }
                Spacer(minLength: 8)
            }
            Text(entry.snapshot.analysis.hasData ? entry.snapshot.analysis.recoveryBand.displayName : "HRV記録待ち")
                .font(.caption.weight(.semibold))
                .foregroundStyle(HRVTheme.scoreColor(entry.snapshot.analysis.recoveryScore))
        }
        .widgetURL(URL(string: "hrvtracker://today"))
    }
}

struct BaselineWidgetView: View {
    let entry: HRVWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("HRVベースライン", systemImage: "waveform.path.ecg")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HRVTheme.mint)
                Spacer()
                Button(intent: RefreshHRVIntent()) {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(HRVTheme.cyan)
            }
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(HRVFormatting.milliseconds(entry.snapshot.analysis.latestMilliseconds))
                        .font(.system(.title, design: .rounded, weight: .bold))
                    Text("最新")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text(HRVFormatting.percent(entry.snapshot.analysis.deltaPercent))
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle((entry.snapshot.analysis.deltaPercent ?? 0) >= 0 ? HRVTheme.mint : HRVTheme.amber)
                    Text("28日差")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Sparkline(values: entry.snapshot.daily.suffix(14).map(\.mean), tint: HRVTheme.cyan)
                .frame(height: 42)
        }
        .widgetURL(URL(string: "hrvtracker://analytics"))
    }
}

struct DetailWidgetView: View {
    let entry: HRVWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("HRVTracker")
                        .font(.headline)
                    Text("更新 \(entry.snapshot.generatedAt.formatted(date: .omitted, time: .shortened))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(intent: RefreshHRVIntent()) {
                    Label("更新", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(HRVTheme.mint)
            }
            HStack(spacing: 16) {
                if entry.snapshot.analysis.hasData {
                    ScoreRing(score: entry.snapshot.analysis.recoveryScore, title: "回復", size: 112)
                } else {
                    VStack(spacing: 2) {
                        Text("—").font(.system(.largeTitle, design: .rounded, weight: .bold))
                        Text("データ待ち").font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(width: 112, height: 112)
                }
                VStack(alignment: .leading, spacing: 8) {
                    WidgetMetric(title: "最新HRV", value: HRVFormatting.milliseconds(entry.snapshot.analysis.latestMilliseconds), tint: HRVTheme.mint)
                    WidgetMetric(title: "28日差", value: HRVFormatting.percent(entry.snapshot.analysis.deltaPercent), tint: HRVTheme.cyan)
                    WidgetMetric(title: "睡眠", value: HRVFormatting.hours(entry.snapshot.sleepHours), tint: HRVTheme.violet)
                }
            }
            Sparkline(values: entry.snapshot.daily.suffix(30).map(\.mean), tint: HRVTheme.mint)
                .frame(height: 56)
            if let insight = entry.snapshot.insights.first {
                Text(insight.title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
        }
        .widgetURL(URL(string: "hrvtracker://analytics"))
    }
}

struct LockScreenWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HRVWidgetEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: entry.snapshot.analysis.recoveryScore, in: 0...100) {
                Image(systemName: "heart.fill")
            } currentValueLabel: {
                Text(HRVFormatting.score(entry.snapshot.analysis.recoveryScore))
                    .font(.system(.title3, design: .rounded, weight: .bold))
            }
            .gaugeStyle(.accessoryCircular)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 3) {
                Text("回復 \(HRVFormatting.score(entry.snapshot.analysis.recoveryScore))")
                    .font(.headline)
                Text("HRV \(HRVFormatting.milliseconds(entry.snapshot.analysis.latestMilliseconds))")
                    .font(.caption)
                Text("28日差 \(HRVFormatting.percent(entry.snapshot.analysis.deltaPercent))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        case .accessoryInline:
            Text("回復 \(HRVFormatting.score(entry.snapshot.analysis.recoveryScore))・HRV \(HRVFormatting.score(entry.snapshot.analysis.latestMilliseconds))ms")
        default:
            Text(HRVFormatting.score(entry.snapshot.analysis.recoveryScore))
        }
    }
}

private struct WidgetMetric: View {
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.monospacedDigit().weight(.bold))
                .foregroundStyle(tint)
        }
    }
}
