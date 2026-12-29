import SwiftUI
import UIKit
import HRVTrackerCore
import HRVTrackerUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppViewModel
    @AppStorage("morningNotificationsEnabled") private var morningNotificationsEnabled = false
    @AppStorage("morningNotificationHour") private var morningNotificationHour = 7
    @AppStorage("morningNotificationMinute") private var morningNotificationMinute = 15
    @AppStorage("morningNotificationTimeMigrated") private var morningNotificationTimeMigrated = false
    @AppStorage("morningNotificationIncludesMetrics") private var morningNotificationIncludesMetrics = false
    @AppStorage("appearancePreference") private var appearancePreference = "system"
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = true
    @State private var showingCacheDeleteConfirmation = false

    var body: some View {
        NavigationStack {
            Form {
                Section("HealthKit") {
                    LabeledContent("スナップショット更新", value: HRVFormatting.compactDate(model.snapshot.generatedAt))
                    LabeledContent("最新HRV記録", value: HRVFormatting.compactDate(model.snapshot.analysis.latestDate))
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Label("アプリ設定を開く", systemImage: "gear")
                    }
                    Button {
                        Task { await model.requestAccessAndRefresh() }
                    } label: {
                        Label("HealthKitデータを更新", systemImage: "arrow.clockwise")
                    }
                    .disabled(model.isRefreshing)
                    Text("データが表示されない場合は、ヘルスケアアプリの共有設定でHRV・睡眠・心拍などの読み取り許可を確認してください。許可がない場合も、プライバシー保護のため「記録なし」と同じ見え方になります。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("通知") {
                    Toggle("朝の回復スコア通知", isOn: $morningNotificationsEnabled)
                        .onChange(of: morningNotificationsEnabled) { _, enabled in
                            Task {
                                if enabled {
                                    let granted = await NotificationManager.requestAuthorization()
                                    if granted {
                                        await NotificationManager.scheduleMorningInsight(hour: morningNotificationHour, minute: morningNotificationMinute, snapshot: model.snapshot, isDemoData: model.usesDemoData, includeMetrics: morningNotificationIncludesMetrics)
                                    } else {
                                        await MainActor.run { morningNotificationsEnabled = false }
                                    }
                                } else {
                                    NotificationManager.disableMorningInsight()
                                }
                            }
                        }
                    if morningNotificationsEnabled {
                        DatePicker("通知時刻", selection: morningNotificationTimeBinding, displayedComponents: .hourAndMinute)
                        Toggle("通知に回復スコアとHRVを表示", isOn: $morningNotificationIncludesMetrics)
                            .onChange(of: morningNotificationIncludesMetrics) { _, _ in
                                Task {
                                    await NotificationManager.scheduleMorningInsight(hour: morningNotificationHour, minute: morningNotificationMinute, snapshot: model.snapshot, isDemoData: model.usesDemoData, includeMetrics: morningNotificationIncludesMetrics)
                                }
                            }
                    }
                    Text("選んだ時刻に最新データの確認を促します。数値表示を有効にすると直近の更新時点の回復スコアとHRVが通知本文に含まれ、ロック画面では見られる可能性があります。通知が許可されない場合は「アプリ設定を開く」から有効にしてください。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("表示") {
                    Picker("外観", selection: $appearancePreference) {
                        Text("ダーク").tag("dark")
                        Text("ライト").tag("light")
                        Text("システム").tag("system")
                    }
                }

                Section("データ") {
                    Button("デモデータを表示") {
                        model.useDemoData()
                    }
                    if model.usesDemoData {
                        Button("デモを終了してHealthKitに接続") {
                            Task { await model.disableDemoDataAndConnect() }
                        }
                    }
                    Button("オンボーディングを再表示") {
                        hasCompletedOnboarding = false
                    }
                    ShareLink(item: ExportService.csvFile(snapshot: model.snapshot, isDemoData: model.usesDemoData)) {
                        Label("CSVファイルを共有", systemImage: "square.and.arrow.up")
                    }
                    Button("アプリ内キャッシュを削除", role: .destructive) {
                        showingCacheDeleteConfirmation = true
                    }
                    Text("キャッシュ削除で表示データ・ウィジェット・通知内容が空状態へ戻り、デモ表示中はデモも終了します。HealthKitの記録は削除されません。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("プライバシー") {
                    Label("解析はデバイス上で完結", systemImage: "lock.shield.fill")
                    Label("外部サーバーへ健康データを送信しない設計", systemImage: "network.slash")
                    Label("HealthKitの生データはCSV共有時のみ日別集計として出力", systemImage: "doc.plaintext")
                    Label("通知の数値表示は標準オフ", systemImage: "bell.badge")
                    Label("ウィジェットは追加した画面にHRV等を表示", systemImage: "rectangle.on.rectangle")
                    Text("データが外に見える主な場所は、自分で有効にした通知・追加したウィジェット/コンプリケーション・共有したCSV/レポートです。共有ファイルには健康関連の集計値が含まれるため、共有先での保管に注意してください。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("アプリについて") {
                    LabeledContent("バージョン", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—")
                    LabeledContent("対象", value: "最新iOS / watchOS")
                    Link("HealthKitについて（Apple）", destination: URL(string: "https://www.apple.com/jp/ios/health/")!)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .navigationTitle("設定")
            .confirmationDialog("アプリ内キャッシュを削除しますか？", isPresented: $showingCacheDeleteConfirmation, titleVisibility: .visible) {
                Button("キャッシュを削除", role: .destructive) {
                    model.clearCachedData()
                }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("アプリに保存したスナップショットとウィジェット表示が消え、通知内容も空状態へ戻ります。デモ表示中はデモも終了します。HealthKit本体の記録は削除されません。")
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
                }
            }
        )
    }
}
