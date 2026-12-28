import Foundation
import SwiftUI
import HRVTrackerCore
import HRVTrackerHealth

@MainActor
final class WatchViewModel: ObservableObject {
    @Published private(set) var snapshot: HRVSnapshot
    @Published var isRefreshing = false
    @Published var errorMessage: String?

    private let service: HealthDataServicing
    private let snapshotStore: SnapshotStore
    private let receiver = WatchSnapshotReceiver()

    init(service: HealthDataServicing = HealthKitService(), snapshotStore: SnapshotStore = SnapshotStore()) {
        self.service = service
        self.snapshotStore = snapshotStore
        self.snapshot = snapshotStore.load() ?? SampleData.snapshot
        receiver.onSnapshot = { [weak self] received in
            self?.apply(received)
        }
    }

    func loadCachedSnapshot() {
        if let cached = snapshotStore.load() {
            snapshot = cached
        }
    }

    func requestAccessAndRefresh() async {
        do {
            _ = try await service.requestAuthorization()
            await refresh()
        } catch {
            errorMessage = "HealthKitへのアクセスを確認できませんでした。iPhoneのヘルスケア設定を確認してください。"
        }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let samples = try await service.fetchHRVSamples(days: 90)
            let resting = try? await service.latestRestingHeartRate()
            let respiratory = try? await service.latestRespiratoryRate()
            let sleep = try? await service.sleepHoursLastNight()
            let mindful = try? await service.mindfulMinutes(days: 7)
            let refreshed = AnalyticsEngine.makeSnapshot(
                samples: samples,
                restingHeartRate: resting,
                respiratoryRate: respiratory,
                sleepHours: sleep,
                mindfulMinutes: mindful
            )
            apply(refreshed)
        } catch {
            errorMessage = "HRVデータを読み込めませんでした。Apple Watchの記録後にもう一度お試しください。"
        }
    }

    func recordMindfulSession(start: Date, end: Date) async -> Bool {
        do {
            try await service.recordMindfulSession(start: start, end: end)
            return true
        } catch {
            errorMessage = "呼吸セッションをHealthKitへ保存できませんでした。ヘルスケアの書き込み許可を確認してください。"
            return false
        }
    }

    private func apply(_ refreshed: HRVSnapshot) {
        withAnimation(.easeInOut(duration: 0.25)) {
            snapshot = refreshed
        }
        snapshotStore.save(refreshed)
    }
}
