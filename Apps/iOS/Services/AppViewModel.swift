import Foundation
import SwiftUI
import HRVTrackerCore
import HRVTrackerHealth
import WidgetKit

@MainActor
final class AppViewModel: ObservableObject {
    enum AuthorizationState: String {
        case unknown
        case authorized
        case unavailable
        case failed
    }

    @Published private(set) var snapshot: HRVSnapshot
    @Published private(set) var authorizationState: AuthorizationState = .unknown
    @Published var isRefreshing = false
    @Published var errorMessage: String?
    @Published var showingError = false

    private let service: HealthDataServicing
    private let snapshotStore: SnapshotStore
    private let connectivity = WatchConnectivityBridge.shared

    init(service: HealthDataServicing = HealthKitService(), snapshotStore: SnapshotStore = SnapshotStore()) {
        self.service = service
        self.snapshotStore = snapshotStore
        self.snapshot = snapshotStore.load() ?? SampleData.snapshot
    }

    func loadCachedSnapshot() {
        if let cached = snapshotStore.load() {
            snapshot = cached
        }
    }

    func requestAccessAndRefresh() async {
        do {
            _ = try await service.requestAuthorization()
            authorizationState = .authorized
            await refresh()
        } catch HealthServiceError.healthDataUnavailable {
            authorizationState = .unavailable
            presentError("このデバイスではHealthKitを利用できません。")
        } catch {
            authorizationState = .failed
            presentError("HealthKitへのアクセス許可を確認できませんでした。設定アプリで許可状態を確認してください。")
        }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        do {
            let samples = try await service.fetchHRVSamples(days: 180)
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
            presentError("HealthKitデータを読み込めませんでした。Apple Watchでの記録後にもう一度お試しください。")
        }
    }

    func apply(_ refreshed: HRVSnapshot) {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
            snapshot = refreshed
        }
        snapshotStore.save(refreshed)
        WidgetCenter.shared.reloadAllTimelines()
        connectivity.send(snapshot: refreshed)
    }

    func useDemoData() {
        apply(SampleData.snapshot)
    }

    private func presentError(_ message: String) {
        errorMessage = message
        showingError = true
    }
}
