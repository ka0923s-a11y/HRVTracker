import Foundation
import SwiftUI
import HRVTrackerCore
import HRVTrackerHealth

@MainActor
final class WatchViewModel: ObservableObject {
    @Published private(set) var snapshot: HRVSnapshot
    @Published var isRefreshing = false
    @Published var errorMessage: String?

    private let service: any HealthDataServicing
    private let snapshotStore: SnapshotStore
    private let receiver = WatchSnapshotReceiver()

    init(service: any HealthDataServicing = HealthKitService(), snapshotStore: SnapshotStore = SnapshotStore()) {
        self.service = service
        self.snapshotStore = snapshotStore
        self.snapshot = snapshotStore.load() ?? AnalyticsEngine.makeSnapshot(samples: [])
        receiver.onSnapshot = { [weak self] received in
            guard let self else { return }
            let hasNewerSnapshot = received.generatedAt > self.snapshot.generatedAt
            let fillsEmptySnapshot = !self.snapshot.analysis.hasData && received.analysis.hasData
            let replacesDataWithEmpty = self.snapshot.analysis.hasData && !received.analysis.hasData
            guard !replacesDataWithEmpty, hasNewerSnapshot || fillsEmptySnapshot else { return }
            self.apply(received, propagate: false)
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

    func refresh(preservingNonEmptySnapshotOnEmptyResult: Bool = false) async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let fetchResult = try await HealthSnapshotBuilder.makeSnapshot(service: service)
            let refreshed = fetchResult.snapshot
            let finalSnapshot: HRVSnapshot
            if preservingNonEmptySnapshotOnEmptyResult && !refreshed.analysis.hasData && snapshot.analysis.hasData {
                finalSnapshot = refreshed.preservingHRVAndFillingMissingMetrics(from: snapshot, unavailableMetrics: fetchResult.unavailableMetrics)
            } else {
                finalSnapshot = refreshed
            }
            apply(finalSnapshot)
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

    private func apply(_ refreshed: HRVSnapshot, propagate: Bool = true) {
        withAnimation(.easeInOut(duration: 0.25)) {
            snapshot = refreshed
        }
        snapshotStore.save(refreshed)
        if propagate {
            receiver.send(snapshot: refreshed)
        }
    }
}
