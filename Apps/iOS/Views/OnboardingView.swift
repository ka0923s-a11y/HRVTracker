import SwiftUI
import HRVTrackerUI
import HRVTrackerCore

struct OnboardingView: View {
    @EnvironmentObject private var model: AppViewModel
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var isRequesting = false

    var body: some View {
        ScrollView {
            VStack(spacing: 26) {
                VStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(HRVTheme.mint.opacity(0.20))
                            .frame(width: 118, height: 118)
                            .blur(radius: 14)
                        Circle()
                            .strokeBorder(HRVTheme.cyan.opacity(0.24), lineWidth: 1)
                            .frame(width: 102, height: 102)
                        PremiumIconBadge(systemImage: "waveform.path.ecg", tint: HRVTheme.mint, size: 78)
                    }
                    Text("HRVTracker")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text("心拍変動から回復状態を、誰でも分かる形で。")
                        .font(.title3.weight(.semibold))
                        .multilineTextAlignment(.center)
                    Text("Apple Watchが記録するHRVを分析し、回復スコア、ベースライン差、長期トレンド、睡眠との関係をプレミアムなUIで可視化します。")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 34)

                VStack(alignment: .leading, spacing: 8) {
                    Label("HRVとは", systemImage: "questionmark.circle.fill")
                        .font(.headline)
                    Text("心拍と心拍の間隔の小さな揺らぎです。体の回復や負荷の手がかりになります。他人の数値ではなく、「いつもの自分」との差を見ることが大切です。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .premiumCard(padding: 14, accent: HRVTheme.cyan)

                VStack(alignment: .leading, spacing: 8) {
                    Label("HRVを記録するには", systemImage: "applewatch")
                        .font(.headline)
                    Text("Apple Watchを装着して眠ると自動で記録されます。今すぐ試す場合はWatchのマインドフルネスAppで呼吸セッションを行い、終了後にこのアプリを更新してください。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .premiumCard(padding: 14, accent: HRVTheme.mint)

                VStack(spacing: 12) {
                    OnboardingFeature(icon: "heart.fill", title: "毎朝の回復スコア", detail: "最新HRVと28日ベースラインを比較し、今日の活動目安を100点満点で表示。", tint: HRVTheme.mint)
                    OnboardingFeature(icon: "chart.line.uptrend.xyaxis", title: "詳細なトレンド解析", detail: "7/28/90日ベースライン、分布、変動性、一貫性、睡眠や安静時心拍との関係を確認。", tint: HRVTheme.cyan)
                    OnboardingFeature(icon: "rectangle.on.rectangle.angled", title: "多数のウィジェット", detail: "ホーム画面、ロック画面、Apple Watchコンプリケーションからすぐ確認。", tint: HRVTheme.violet)
                    OnboardingFeature(icon: "lock.shield.fill", title: "プライバシー重視", detail: "データはHealthKitとデバイス内で処理。解析結果を外部サーバーへ送信しません。", tint: HRVTheme.amber)
                }



                VStack(alignment: .leading, spacing: 10) {
                    Label("最初の数日の流れ", systemImage: "calendar.circle.fill")
                        .font(.headline)
                    OnboardingTimelineRow(when: "今日", text: "Apple Watchを装着して眠り、翌朝に最新値を確認します。初日は記録が少なく「データ不足」と出ることがあります。")
                    OnboardingTimelineRow(when: "3〜7日", text: "睡眠との関係や週次比較が少しずつ分かり始めます。まずは同じ時間帯で記録を続けます。")
                    OnboardingTimelineRow(when: "28日", text: "いつもの自分に近いベースラインができ、回復スコアの比較精度が上がります。")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .premiumCard(padding: 14, accent: HRVTheme.violet)

                VStack(alignment: .leading, spacing: 10) {
                    Label("HealthKitで読み込むデータ", systemImage: "list.bullet.clipboard.fill")
                        .font(.headline)
                    AccessPurposeRow(title: "心拍変動（HRV）", detail: "回復スコア、ベースライン、トレンドの中心データ")
                    AccessPurposeRow(title: "睡眠・安静時心拍・呼吸数", detail: "HRVの変化を生活データとあわせて理解するため")
                    AccessPurposeRow(title: "マインドフルネス・運動時間", detail: "回復行動と負荷の関係を見るため")
                    Text("iOSではHealthKitの読み取りだけを行い、書き込みは行いません。Apple Watchの呼吸セッションを保存する場合だけ、Watch側でマインドフルネス保存の許可を使います。解析はデバイス上で完結し、外部サーバーへ健康データを送信しません。許可はいつでもヘルスケアアプリから変更できます。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .premiumCard(padding: 14, accent: HRVTheme.mint)

                VStack(spacing: 12) {
                    Button {
                        isRequesting = true
                        Task {
                            let connected = await model.requestAccessAndRefresh()
                            isRequesting = false
                            if connected {
                                hasCompletedOnboarding = true
                            }
                        }
                    } label: {
                        HStack {
                            if isRequesting { ProgressView().tint(HRVTheme.onAccent) }
                            Text(isRequesting ? "HealthKitに接続中…" : "HealthKitに接続")
                                .lineLimit(2)
                                .minimumScaleFactor(0.85)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .buttonStyle(PremiumPrimaryButtonStyle(tint: HRVTheme.mint))
                    .disabled(isRequesting)

                    Button("デモデータで見る") {
                        model.useDemoData()
                        hasCompletedOnboarding = true
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(HRVTheme.cyan)

                    Button("あとで設定する") {
                        hasCompletedOnboarding = true
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    Text("あとから「設定 → HealthKit → データを更新」で接続できます")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 6)

                Text("HRVTrackerは医療機器ではありません。数値は健康状態の理解を助ける参考情報です。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 28)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: HRVTheme.narrowContentMaxWidth)
            .frame(maxWidth: .infinity)
        }
    }
}

private struct OnboardingFeature: View {
    let icon: String
    let title: String
    let detail: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            PremiumIconBadge(systemImage: icon, tint: tint, size: 38)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .premiumCard(padding: 14, accent: tint)
    }
}



private struct OnboardingTimelineRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let when: String
    let text: String

    var body: some View {
        if dynamicTypeSize >= .xLarge {
            VStack(alignment: .leading, spacing: 4) {
                whenText
                detailText
            }
            .accessibilityElement(children: .combine)
        } else {
            HStack(alignment: .top, spacing: 10) {
                whenText
                    .frame(width: 52, alignment: .leading)
                detailText
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var whenText: some View {
        Text(when)
            .font(.caption.monospacedDigit().weight(.bold))
            .foregroundStyle(HRVTheme.cyan)
    }

    private var detailText: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct AccessPurposeRow: View {
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(HRVTheme.mint)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

