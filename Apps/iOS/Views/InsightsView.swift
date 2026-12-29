import SwiftUI
import HRVTrackerCore
import HRVTrackerUI

struct InsightsView: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    insightPrioritySummary
                    ForEach(model.snapshot.insights) { insight in
                        InsightCard(insight: insight)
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
        .premiumCard()
    }

    private var educationSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("HRVを読み解くコツ", systemImage: "book.fill")
                .font(.headline)
            EducationRow(title: "単日よりベースライン", detail: "HRVは日によって大きく変わります。重要なのは自分の通常範囲からどれだけ外れているかです。")
            EducationRow(title: "高いほど常に良いわけではない", detail: "急激な上昇は回復だけでなく疲労後の反応や測定条件の差でも起こります。継続的な傾向を見ましょう。")
            EducationRow(title: "測定条件をそろえる", detail: "睡眠中や起床直後など同じ条件で記録された値ほど比較精度が高まります。")
            EducationRow(title: "症状を優先する", detail: "数値が良くても強い疲労や痛み、めまい等がある場合は活動を控え、必要に応じて医療機関へ相談してください。")
            NavigationLink {
                GlossaryView()
            } label: {
                Label("用語集と安全な読み方", systemImage: "book.closed.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HRVTheme.mint)
            }
        }
        .premiumCard()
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
        .premiumCard()
    }
}

private struct EducationRow: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
