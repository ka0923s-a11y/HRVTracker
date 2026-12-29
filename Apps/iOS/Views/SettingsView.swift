import SwiftUI
import UIKit
import HRVTrackerCore
import HRVTrackerUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppViewModel
    @AppStorage("morningNotificationsEnabled") private var morningNotificationsEnabled = false
    @AppStorage("morningNotificationTime") private var morningNotificationTime = Calendar.current.date(bySettingHour: 7, minute: 15, second: 0, of: Date()) ?? Date()
    @AppStorage("appearancePreference") private var appearancePreference = "system"
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = true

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
                }

                Section("通知") {
                    Toggle("朝の回復スコア通知", isOn: $morningNotificationsEnabled)
                        .onChange(of: morningNotificationsEnabled) { _, enabled in
                            Task {
                                if enabled {
                                    let granted = await NotificationManager.requestAuthorization()
                                    if granted {
                                        await NotificationManager.scheduleMorningInsight(at: morningNotificationTime)
                                    } else {
                                        await MainActor.run { morningNotificationsEnabled = false }
                                    }
                                } else {
                                    NotificationManager.disableMorningInsight()
                                }
                            }
                        }
                    if morningNotificationsEnabled {
                        DatePicker("通知時刻", selection: $morningNotificationTime, displayedComponents: .hourAndMinute)
                            .onChange(of: morningNotificationTime) { _, time in
                                Task { await NotificationManager.scheduleMorningInsight(at: time) }
                            }
                    }
                    Text("選んだ時刻に最新データの確認を促します。数値は開いた時点の最新スナップショットで表示されます。通知が許可されない場合は「アプリ設定を開く」から有効にしてください。")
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
                    ShareLink(item: ExportService.csv(snapshot: model.snapshot, isDemoData: model.usesDemoData)) {
                        Label("CSVを共有", systemImage: "square.and.arrow.up")
                    }
                    Button("アプリ内キャッシュを削除", role: .destructive) {
                        model.clearCachedData()
                    }
                    Text("キャッシュ削除でアプリ内の表示データは消えますが、HealthKitの記録は削除されません。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("プライバシー") {
                    Label("解析はデバイス上で完結", systemImage: "lock.shield.fill")
                    Label("外部サーバーへ健康データを送信しない設計", systemImage: "network.slash")
                    Label("HealthKitの生データはCSV共有時のみ日別集計として出力", systemImage: "doc.plaintext")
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
        }
    }
}
