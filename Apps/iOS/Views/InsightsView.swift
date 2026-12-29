import SwiftUI
import HRVTrackerCore
import HRVTrackerUI

struct InsightsView: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if model.snapshot.insights.isEmpty {
                        emptyInsightSection
                    } else {
                        if !model.snapshot.analysis.hasData {
                            noHRVConnectionNotice
                        }
                        insightPrioritySummary
                        ForEach(model.snapshot.insights) { insight in
                            InsightCard(insight: insight)
                        }
                    }
                    educationSection
                    disclaimerSection
                }
                .padding(.horizontal)
                .frame(maxWidth: HRVTheme.narrowContentMaxWidth)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("洞察")
        }
    }


    private var emptyInsightSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("まだ洞察を作成できません", systemImage: "exclamationmark.magnifyingglass")
                .font(.headline)
                .foregroundStyle(HRVTheme.cyan)
            Text("HRVの記録が不足しているため、根拠の薄い提案は表示していません。Apple Watchを装着して眠るか、WatchのマインドフルネスAppで呼吸セッションを行うと、翌回更新からベースラインと洞察を作成できます。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                Task { await model.requestAccessAndRefresh() }
            } label: {
                Text(model.isRefreshing ? "更新中…" : "HealthKitに接続して更新")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(HRVTheme.onAccent)
            }
            .buttonStyle(PremiumPrimaryButtonStyle(tint: HRVTheme.mint))
            .disabled(model.isRefreshing)
        }
        .premiumCard(accent: HRVTheme.cyan)
    }

    private var noHRVConnectionNotice: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("HRVは未取得です", systemImage: "waveform.path.ecg")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(HRVTheme.cyan)
            Text("睡眠など利用可能な記録からの洞察は下に表示しています。HRVベースラインを作成するには、Apple WatchでのHRV記録が必要です。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                Task { await model.requestAccessAndRefresh() }
            } label: {
                Text(model.isRefreshing ? "更新中…" : "HealthKitに接続して更新")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HRVTheme.onAccent)
            }
            .buttonStyle(PremiumPrimaryButtonStyle(tint: HRVTheme.mint))
            .disabled(model.isRefreshing)
        }
        .compactCard(accent: HRVTheme.cyan)
    }

    private var insightPrioritySummary: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label("重要な順に最大5件", systemImage: "arrow.down.circle.fill")
                    .font(.headline)
                Spacer()
                Text("\(model.snapshot.insights.count)件")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text("まず対応を検討したい注意を上に、良い変化はその下に表示します。記録不足で判断しにくい場合は件数を絞ります。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .premiumCard(accent: HRVTheme.cyan)
    }

    private var educationSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("HRVを読み解くコツ", systemImage: "book.fill")
                .font(.headline)
            EducationRow(title: "単日よりベースライン", detail: "HRVは日によって大きく変わります。重要なのは自分の通常範囲からどれだけ外れているかです。", icon: "chart.bar.fill", tint: HRVTheme.cyan)
            EducationRow(title: "高いほど常に良いわけではない", detail: "急激な上昇は回復だけでなく疲労後の反応や測定条件の差でも起こります。継続的な傾向を見ましょう。", icon: "arrow.up.arrow.down", tint: HRVTheme.amber)
            EducationRow(title: "測定条件をそろえる", detail: "睡眠中や起床直後など同じ条件で記録された値ほど比較精度が高まります。", icon: "clock.fill", tint: HRVTheme.violet)
            EducationRow(title: "症状を優先する", detail: "数値が良くても強い疲労や痛み、めまい等がある場合は活動を控え、必要に応じて医療機関へ相談してください。", icon: "cross.case.fill", tint: HRVTheme.rose)
            NavigationLink {
                GlossaryView()
            } label: {
                Label("用語集と安全な読み方", systemImage: "book.closed.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HRVTheme.mint)
            }
        }
        .premiumCard(accent: HRVTheme.mint)
    }

    private var disclaimerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("重要な注意", systemImage: "exclamationmark.shield.fill")
                .font(.headline)
                .foregroundStyle(HRVTheme.amber)
            Text("HRVTrackerは健康理解を助けるウェルネスアプリであり、医療機器ではありません。不整脈、胸痛、失神、呼吸困難などの症状がある場合は数値に関係なく医療機関を受診してください。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .premiumCard(accent: HRVTheme.amber)
    }
}

private struct EducationRow: View {
    let title: String
    let detail: String
    let icon: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            PremiumIconBadge(systemImage: icon, tint: tint, size: 28)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
