import SwiftUI
import HRVTrackerUI

struct GlossaryView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                introSection
                basicsSection
                interpretationSection
                safetySection
            }
            .padding(.horizontal)
            .frame(maxWidth: HRVTheme.contentMaxWidth)
            .frame(maxWidth: .infinity)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .navigationTitle("用語と安全な読み方")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var introSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("数値は診断ではなく比較の材料", systemImage: "heart.text.square.fill")
                .font(.headline)
            Text("HRVTrackerの値は「他の人」と比べるものではなく、いつもの自分と同じ条件で比べるためのものです。体調や症状があるときは、スコアよりも体感を優先してください。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .premiumCard(accent: HRVTheme.mint)
    }

    private var basicsSection: some View {
        GlossarySection(title: "基本の用語", icon: "book.fill", tint: HRVTheme.mint) {
            GlossaryTermRow(
                title: "HRV（SDNN）",
                detail: "心拍間隔のばらつきをミリ秒で表した指標です。一般に自律神経の柔軟さと関係しますが、単独で病気や体力を断定できません。",
                icon: "waveform.path.ecg",
                tint: HRVTheme.mint
            )
            GlossaryTermRow(
                title: "ベースライン",
                detail: "直近の完了した日から算出した自分の通常値です。アプリでは午前4〜10時の記録を優先し、測定条件の差を小さくします。",
                icon: "chart.bar.fill",
                tint: HRVTheme.cyan
            )
            GlossaryTermRow(
                title: "ベースライン成熟度",
                detail: "比較に使える完了日が28日分そろうまでの進み具合です。公平さを保つため、記録中の今日はベースラインへ含めません。日数が少ないほどスコアは暫定的です。",
                icon: "calendar.badge.clock",
                tint: HRVTheme.cyan
            )
            GlossaryTermRow(
                title: "回復スコア",
                detail: "ベースライン差、通常との差、14日の傾き、ばらつきを0〜100にまとめた目安です。高いほど回復している可能性を示しますが、医療評価ではありません。",
                icon: "speedometer",
                tint: HRVTheme.violet
            )
            GlossaryTermRow(
                title: "Zスコア",
                detail: "今日の値が自分の通常範囲からどれくらい離れているかを示します。0に近いほど通常通り、大きいほど普段と違う状態です。",
                icon: "ruler.fill",
                tint: HRVTheme.rose
            )
            GlossaryTermRow(
                title: "負荷の目安",
                detail: "100−回復スコアで求める逆指標です。心理的ストレスの直接測定ではなく、回復余裕が少ない度合いとして読みます。",
                icon: "brain.head.profile",
                tint: HRVTheme.amber
            )
        }
    }

    private var interpretationSection: some View {
        GlossarySection(title: "グラフと統計の読み方", icon: "chart.xyaxis.line", tint: HRVTheme.cyan) {
            GlossaryTermRow(
                title: "14日の傾き",
                detail: "2週間の平均的な変化量です。未来を予測するものではなく、継続的に上がっているか下がっているかを見るための補助線です。",
                icon: "arrow.up.forward",
                tint: HRVTheme.cyan
            )
            GlossaryTermRow(
                title: "ばらつき",
                detail: "日ごとの値がどれだけ動くかを示します。大きい場合は体調変化だけでなく、測定時間や記録不足の影響も考えます。",
                icon: "waveform.path",
                tint: HRVTheme.amber
            )
            GlossaryTermRow(
                title: "睡眠リズムのばらつき",
                detail: "直近7夜の就寝時刻または睡眠時間がどれだけ動くかです。睡眠時間には途中で目覚めていた時間を含めず、日中の仮眠は除きます。就寝90分・睡眠時間1.5時間以上のばらつきは生活リズムの波として確認します。",
                icon: "bed.double.fill",
                tint: HRVTheme.violet
            )
            GlossaryTermRow(
                title: "相関係数",
                detail: "2つの指標が同じ方向に動く傾向です。因果関係ではないため、睡眠とHRVに相関があっても睡眠だけが原因とは限りません。",
                icon: "link",
                tint: HRVTheme.violet
            )
            GlossaryTermRow(
                title: "測定条件",
                detail: "HRVは睡眠中・起床直後・運動後で変わります。Apple Watchは静止時に自動記録し、純正マインドフルネスの呼吸セッションでも測定します。同じ時間帯の記録が増えるほど比較が安定します。",
                icon: "clock.fill",
                tint: HRVTheme.mint
            )
            GlossaryTermRow(
                title: "測定時間帯の傾向",
                detail: "個別測定が深夜・午前帯・日中・夜のどこに集まっているかを示します。時間帯ごとの平均差は体内時計の影響を受けるため、回復の良し悪しではなく測定条件として読みます。",
                icon: "clock.arrow.circlepath",
                tint: HRVTheme.cyan
            )
            GlossaryTermRow(
                title: "測定の提供元",
                detail: "HealthKitへHRVを記録したアプリやデバイスごとの件数・割合・平均です。提供元や記録方法が変わると測定条件も変わることがあるため、平均差だけで回復状態を判断しません。",
                icon: "applewatch",
                tint: HRVTheme.mint
            )
        }
    }

    private var safetySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("安全に使うために", systemImage: "cross.case.fill")
                .font(.headline)
            SafetyRow(
                title: "様子を見る目安",
                detail: "症状がなく、スコアだけが少し低い場合は、睡眠・水分・休息を優先して数日の傾向を見ます。",
                tint: HRVTheme.mint
            )
            SafetyRow(
                title: "医療機関へ相談",
                detail: "胸痛、失神、ひどい息切れ、動悸、めまいなどがある場合、または症状が続く場合は数値に関係なく医療機関へ相談してください。",
                tint: HRVTheme.amber
            )
            SafetyRow(
                title: "急な強い症状",
                detail: "強い胸痛、意識消失、重い呼吸困難など緊急性が疑われる場合は、地域の緊急通報番号へ連絡してください。",
                tint: HRVTheme.rose
            )
            Text("HRVTrackerは医療機器ではなく、疾病の診断・治療・予防を目的としません。")
                .font(.caption.weight(.semibold))
                .foregroundStyle(HRVTheme.amber)
        }
        .premiumCard(accent: HRVTheme.rose)
    }
}

private struct GlossarySection<Content: View>: View {
    let title: String
    let icon: String
    let tint: Color
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: icon)
                .font(.headline)
                .foregroundStyle(tint)
            content
        }
        .premiumCard(accent: tint)
    }
}

private struct GlossaryTermRow: View {
    let title: String
    let detail: String
    let icon: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            PremiumIconBadge(systemImage: icon, tint: tint, size: 30)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct SafetyRow: View {
    let title: String
    let detail: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: "circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .labelStyle(.titleAndIcon)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
