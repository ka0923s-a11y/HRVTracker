import SwiftUI
import UIKit
import UniformTypeIdentifiers
import HRVTrackerCore
import HRVTrackerUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppViewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage("morningNotificationsEnabled") private var morningNotificationsEnabled = false
    @AppStorage("morningNotificationHour") private var morningNotificationHour = 7
    @AppStorage("morningNotificationMinute") private var morningNotificationMinute = 15
    @AppStorage("morningNotificationTimeMigrated") private var morningNotificationTimeMigrated = false
    @AppStorage("morningNotificationIncludesMetrics") private var morningNotificationIncludesMetrics = false
    @AppStorage("appearancePreference") private var appearancePreference = "system"
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = true
    @State private var showingCacheDeleteConfirmation = false
    @State private var showingHealthExportImporter = false
    @State private var healthExportAlertTitle = ""
    @State private var healthExportAlertMessage = ""
    @State private var showingHealthExportAlert = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    healthKitCard
                    healthExportCard
                    notificationCard
                    widgetGuideCard
                    appearanceCard
                    dataCard
                    privacyCard
                    aboutCard
                }
                .padding(.horizontal)
                .frame(maxWidth: HRVTheme.narrowContentMaxWidth)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(Color.clear)
            .navigationTitle("設定")
            .confirmationDialog("アプリ内キャッシュを削除しますか？", isPresented: $showingCacheDeleteConfirmation, titleVisibility: .visible) {
                Button("キャッシュを削除", role: .destructive) {
                    model.clearCachedData()
                }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("アプリに保存したスナップショットとウィジェット表示が消え、通知内容も空状態へ戻ります。デモ表示中はデモも終了します。HealthKit本体の記録は削除されません。接続を残したまま次回更新すると、表示用キャッシュは再生成されます。")
            }
            .fileImporter(isPresented: $showingHealthExportImporter, allowedContentTypes: [.xml], allowsMultipleSelection: false) { result in
                guard case .success(let urls) = result, let url = urls.first else { return }
                importHealthExport(from: url)
            }
            .alert(healthExportAlertTitle, isPresented: $showingHealthExportAlert) {
                Button("閉じる", role: .cancel) {}
            } message: {
                Text(healthExportAlertMessage)
            }
            .task {
                guard !morningNotificationTimeMigrated else { return }
                if let legacyTime = UserDefaults.standard.object(forKey: "morningNotificationTime") as? Date {
                    let components = Calendar.current.dateComponents([.hour, .minute], from: legacyTime)
                    morningNotificationHour = components.hour ?? 7
                    morningNotificationMinute = components.minute ?? 15
                    UserDefaults.standard.removeObject(forKey: "morningNotificationTime")
                }
                morningNotificationTimeMigrated = true
            }
        }
    }

    private var healthKitCard: some View {
        SettingsCard(title: "HealthKit", systemImage: "heart.text.square.fill", tint: HRVTheme.mint) {
            SettingsInfoRow(title: "スナップショット更新", value: HRVFormatting.compactDate(model.snapshot.generatedAt))
            SettingsInfoRow(title: "最新HRV記録", value: HRVFormatting.compactDate(model.snapshot.analysis.latestDate))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 135), spacing: 10)], spacing: 10) {
                settingsActionButton(title: "アプリ設定", systemImage: "gear", tint: HRVTheme.cyan) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                settingsActionButton(title: model.isRefreshing ? "更新中" : "データを更新", systemImage: "arrow.clockwise", tint: HRVTheme.mint) {
                    Task { await model.requestAccessAndRefresh() }
                }
                .disabled(model.isRefreshing)
            }
            Text("データが表示されない場合は、ヘルスケアアプリの共有設定でHRV・睡眠・心拍などの読み取り許可を確認してください。許可がない場合も、プライバシー保護のため「記録なし」と同じ見え方になります。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var healthExportCard: some View {
        SettingsCard(title: "書き出しデータ取り込み", systemImage: "square.and.arrow.down.fill", tint: HRVTheme.violet) {
            Text("HealthKitへ直接接続できない署名状態でも、ヘルスケアAppが書き出したXMLからHRV・睡眠・安静時心拍・呼吸数・運動・マインドフルネスを読み込めます。データはこのデバイス内だけで解析します。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            WidgetGuideRow(number: 1, title: "ヘルスケアで書き出す", detail: "ヘルスケアApp → 右上のプロフィールアイコン →「すべてのヘルスケアデータを書き出す」")
            WidgetGuideRow(number: 2, title: "ZIPを展開する", detail: "ファイルAppでexport.zipをタップして展開し、apple_health_exportフォルダ内のexport.xmlを使える状態にする")
            WidgetGuideRow(number: 3, title: "XMLを選ぶ", detail: "下のボタンからexport.xmlを選択すると、大きなファイルもストリーミングで解析します")
            settingsActionButton(title: model.isImportingHealthExport ? "取り込み中" : "export.xmlを取り込む", systemImage: model.isImportingHealthExport ? "hourglass" : "doc.badge.plus", tint: HRVTheme.violet) {
                showingHealthExportImporter = true
            }
            .disabled(model.isImportingHealthExport)
            if model.isImportingHealthExport {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("健康データを解析しています。大きな書き出しでは数分かかることがあります。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let importedAt = model.snapshot.healthExportImportedAt {
                VStack(alignment: .leading, spacing: 5) {
                    SettingsInfoRow(title: "XML取り込み", value: HRVFormatting.compactDate(importedAt))
                    Text("現在の解析は直接HealthKitではなく書き出しXML由来です。最新データにするには、新しく書き出して再度取り込んでください。")
                        .font(.caption2)
                        .foregroundStyle(HRVTheme.violet)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .compactCard(padding: 10, accent: HRVTheme.violet)
            }
            Text("手動取り込みのため自動更新はされません。無料再署名ではアプリ間共有が制限され、ウィジェットやApple Watchへ反映できない場合があります。ZIPのままでは読めないため、必ず展開後のexport.xmlを選んでください。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var notificationCard: some View {
        SettingsCard(title: "通知", systemImage: "bell.badge.fill", tint: HRVTheme.amber) {
            Toggle("朝の回復スコア通知", isOn: $morningNotificationsEnabled)
                .tint(HRVTheme.amber)
                .onChange(of: morningNotificationsEnabled) { _, enabled in
                    Task {
                        if enabled {
                            let granted = await NotificationManager.requestAuthorization()
                            if granted {
                                await NotificationManager.scheduleMorningInsight(hour: morningNotificationHour, minute: morningNotificationMinute, snapshot: model.snapshot, isDemoData: model.usesDemoData, includeMetrics: morningNotificationIncludesMetrics)
                                BackgroundRefreshManager.schedule()
                            } else {
                                await MainActor.run { morningNotificationsEnabled = false }
                            }
                        } else {
                            NotificationManager.disableMorningInsight()
                            BackgroundRefreshManager.schedule()
                        }
                    }
                }
            if morningNotificationsEnabled {
                DatePicker("通知時刻", selection: morningNotificationTimeBinding, displayedComponents: .hourAndMinute)
                Toggle("通知に回復スコアとHRVを表示", isOn: $morningNotificationIncludesMetrics)
                    .tint(HRVTheme.amber)
                    .onChange(of: morningNotificationIncludesMetrics) { _, _ in
                        Task {
                            await NotificationManager.scheduleMorningInsight(hour: morningNotificationHour, minute: morningNotificationMinute, snapshot: model.snapshot, isDemoData: model.usesDemoData, includeMetrics: morningNotificationIncludesMetrics)
                            BackgroundRefreshManager.schedule()
                        }
                    }
            }
            VStack(alignment: .leading, spacing: 6) {
                Label("通知プレビュー", systemImage: "bell.badge.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HRVTheme.amber)
                Text("今日のコンディションを確認")
                    .font(.caption.weight(.semibold))
                Text(NotificationCopy.morningBody(snapshot: morningNotificationIncludesMetrics ? model.snapshotForNotificationPreview() : nil, isDemoData: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if model.usesDemoData {
                    Text("デモ表示中も通知には実データだけが使われます")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .compactCard(padding: 10, accent: HRVTheme.amber)
            .accessibilityElement(children: .combine)
            Text("選んだ時刻に最新データの確認を促します。数値表示を有効にすると直近の更新時点の回復スコアとHRVが通知本文に含まれ、ロック画面では見られる可能性があります。通知は配信時に再計算されず、直前のバックグラウンド更新が失敗すると古い記録日つきの内容になることがあります。通知が許可されない場合は「アプリ設定を開く」から有効にしてください。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var widgetGuideCard: some View {
        SettingsCard(title: "ウィジェット", systemImage: "rectangle.on.rectangle.angled", tint: HRVTheme.cyan) {
            Text("ホーム画面4種類・ロック画面1種類・Apple Watchコンプリケーション4種類を用意しています。追加後はアプリやウィジェットの更新ボタンで最新化できます。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            WidgetGuideRow(number: 1, title: "ホーム画面", detail: "ホーム画面を長押し → 左上の「+」→ HRVTrackerを検索 → 回復・ベースライン・詳細・ウェルネスから選ぶ")
            WidgetGuideRow(number: 2, title: "ロック画面", detail: "ロック画面を長押し →「カスタマイズ」→ ウィジェット領域 → HRVTrackerを選ぶ")
            WidgetGuideRow(number: 3, title: "Apple Watch", detail: "文字盤を長押し →「編集」→ コンプリケーション → HRVTrackerを選ぶ")
            Text("ウィジェットはデバイス上の共有キャッシュを使います。通知と同様、ロック画面では最新の健康指標が見られる場合があります。")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var appearanceCard: some View {
        SettingsCard(title: "表示", systemImage: "circle.lefthalf.filled", tint: HRVTheme.violet) {
            if dynamicTypeSize >= .xLarge {
                Picker("外観", selection: $appearancePreference) {
                    Text("システム").tag("system")
                    Text("ダーク").tag("dark")
                    Text("ライト").tag("light")
                }
                .pickerStyle(.menu)
            } else {
                Picker("外観", selection: $appearancePreference) {
                    Text("システム").tag("system")
                    Text("ダーク").tag("dark")
                    Text("ライト").tag("light")
                }
                .pickerStyle(.segmented)
            }
            Text("アプリの背景色とアクセントカラーは選択した外観に追従します。システムはiOSの表示設定に合わせます。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var dataCard: some View {
        SettingsCard(title: "データ", systemImage: "externaldrive.fill", tint: HRVTheme.cyan) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 135), spacing: 10)], spacing: 10) {
                settingsActionButton(title: "デモを表示", systemImage: "eye.fill", tint: HRVTheme.cyan) {
                    model.useDemoData()
                }
                if model.usesDemoData {
                    settingsActionButton(title: "デモ終了", systemImage: "heart.text.square.fill", tint: HRVTheme.mint) {
                        Task { await model.disableDemoDataAndConnect() }
                    }
                }
            }
            settingsActionButton(title: "オンボーディングを再表示", systemImage: "questionmark.circle.fill", tint: HRVTheme.violet) {
                hasCompletedOnboarding = false
            }
            ShareLink(item: ExportService.csvFile(snapshot: model.snapshot, isDemoData: model.usesDemoData), preview: SharePreview("HRV日別CSV")) {
                Label("CSVファイルを共有", systemImage: "square.and.arrow.up")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(HRVTheme.onAccent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(HRVTheme.accentGradient(for: HRVTheme.cyan), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
            .buttonStyle(.plain)
            Text(model.usesDemoData ? "共有CSVにはデモデータが含まれます。実データと混同されないよう、ファイルにもデモ表示が記載されます。" : "共有CSVには日別HRVに加え、睡眠・安静時心拍などの健康関連集計値が含まれます。共有先での保管に注意してください。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            settingsActionButton(title: "アプリ内キャッシュを削除", systemImage: "trash.fill", tint: HRVTheme.rose) {
                showingCacheDeleteConfirmation = true
            }
            Text("キャッシュ削除で表示データ・ウィジェット・通知内容が空状態へ戻り、デモ表示中はデモも終了します。HealthKitの記録は削除されません。接続を残したまま次回更新するとキャッシュは再生成されます。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var privacyCard: some View {
        SettingsCard(title: "プライバシー", systemImage: "lock.shield.fill", tint: HRVTheme.mint) {
            PrivacyFeatureRow(text: "解析はデバイス上で完結", systemImage: "lock.shield.fill", tint: HRVTheme.mint)
            PrivacyFeatureRow(text: "外部サーバーへ健康データを送信しない設計", systemImage: "network.slash", tint: HRVTheme.cyan)
            PrivacyFeatureRow(text: "アプリ切替画面では数値を隠す", systemImage: "eye.slash.fill", tint: HRVTheme.violet)
            PrivacyFeatureRow(text: "再生成できる解析キャッシュはバックアップ対象外", systemImage: "externaldrive.badge.xmark", tint: HRVTheme.cyan)
            PrivacyFeatureRow(text: "通知の数値表示は標準オフ", systemImage: "bell.badge", tint: HRVTheme.amber)
            PrivacyFeatureRow(text: "共有時だけCSV/レポートを作成", systemImage: "doc.plaintext", tint: HRVTheme.rose)
            Text("データが外に見える主な場所は、自分で有効にした通知・追加したウィジェット/コンプリケーション・共有したCSV/レポートです。共有ファイルには健康関連の集計値が含まれるため、共有先での保管に注意してください。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var aboutCard: some View {
        SettingsCard(title: "アプリについて", systemImage: "info.circle.fill", tint: HRVTheme.violet) {
            SettingsInfoRow(title: "バージョン", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—")
            SettingsInfoRow(title: "対象", value: "最新iOS / watchOS")
            Link(destination: URL(string: "https://www.apple.com/jp/ios/health/")!) {
                Label("HealthKitについて（Apple）", systemImage: "arrow.up.right.square")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(HRVTheme.cyan)
            }
        }
    }

    private func importHealthExport(from url: URL) {
        Task { @MainActor in
            do {
                let result = try await model.importHealthExport(from: url)
                healthExportAlertTitle = "取り込み完了"
                var parts = ["HRV \(result.hrvSampleCount)件"]
                if result.restingHeartRateCount > 0 { parts.append("安静時心拍 \(result.restingHeartRateCount)件") }
                if result.sleepIntervalCount > 0 { parts.append("睡眠区間 \(result.sleepIntervalCount)件") }
                if result.workoutCount > 0 { parts.append("運動 \(result.workoutCount)件") }
                healthExportAlertMessage = parts.joined(separator: "、") + "を解析しました。最新データにするには、ヘルスケアAppから再度書き出して取り込んでください。"
            } catch {
                healthExportAlertTitle = "取り込めませんでした"
                healthExportAlertMessage = healthExportErrorMessage(for: error)
            }
            showingHealthExportAlert = true
        }
    }

    private func healthExportErrorMessage(for error: Error) -> String {
        if let importError = error as? HealthExportImportError {
            switch importError {
            case .unreadableFile:
                return "export.xmlを開けませんでした。ファイルAppでZIPを展開し、apple_health_exportフォルダ内のexport.xmlを選んでください。"
            case .invalidXML:
                return "XMLが途中で切れているか壊れています。ヘルスケアAppから書き出し直したexport.xmlを選んでください。"
            case .notHealthExport:
                return "ヘルスケアAppの書き出しXMLではありません。apple_health_exportフォルダ内のexport.xmlを選んでください。"
            case .noHRVSamples:
                return "XML内に直近180日のHRV（SDNN）記録が見つかりませんでした。Apple WatchでHRVが記録されているか確認してください。"
            case .importInProgress:
                return "現在の取り込みが完了するまでお待ちください。"
            }
        }
        return "export.xmlの解析中に予期しない問題が発生しました。ファイルサイズが大きい場合は、デバイスの空き容量とバッテリーを確保して再試行してください。"
    }

    private func settingsActionButton(title: String, systemImage: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
        }
        .buttonStyle(.bordered)
        .tint(tint)
    }

    private var morningNotificationTime: Date {
        Calendar.current.date(bySettingHour: morningNotificationHour, minute: morningNotificationMinute, second: 0, of: Date()) ?? Date()
    }

    private var morningNotificationTimeBinding: Binding<Date> {
        Binding(
            get: { morningNotificationTime },
            set: { time in
                let components = Calendar.current.dateComponents([.hour, .minute], from: time)
                morningNotificationHour = components.hour ?? morningNotificationHour
                morningNotificationMinute = components.minute ?? morningNotificationMinute
                Task {
                    await NotificationManager.scheduleMorningInsight(hour: morningNotificationHour, minute: morningNotificationMinute, snapshot: model.snapshot, isDemoData: model.usesDemoData, includeMetrics: morningNotificationIncludesMetrics)
                    BackgroundRefreshManager.schedule()
                }
            }
        )
    }
}


private struct WidgetGuideRow: View {
    let number: Int
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.caption.monospacedDigit().weight(.bold))
                .foregroundStyle(HRVTheme.onAccent)
                .frame(width: 22, height: 22)
                .background(HRVTheme.cyan, in: Circle())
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

private struct SettingsCard<Content: View>: View {
    let title: String
    let systemImage: String
    let tint: Color
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .foregroundStyle(tint)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .premiumCard(accent: tint)
    }
}

private struct SettingsInfoRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let title: String
    let value: String

    var body: some View {
        if dynamicTypeSize >= .xLarge {
            VStack(alignment: .leading, spacing: 4) {
                titleText
                valueText
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                titleText
                Spacer(minLength: 8)
                valueText
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    private var titleText: some View {
        Text(title)
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }

    private var valueText: some View {
        Text(value)
            .font(.subheadline.monospacedDigit().weight(.semibold))
            .lineLimit(2)
            .minimumScaleFactor(0.85)
    }
}

private struct PrivacyFeatureRow: View {
    let text: String
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(spacing: 10) {
            PremiumIconBadge(systemImage: systemImage, tint: tint, size: 28)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}
