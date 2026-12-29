import Foundation
import SwiftUI
import UIKit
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
    @Published private(set) var usesDemoData = false
    @Published private(set) var authorizationState: AuthorizationState = .unknown
    @Published var isRefreshing = false
    @Published var errorMessage: String?
    @Published var showingError = false

    private let service: any HealthDataServicing
    private let snapshotStore: SnapshotStore
    private let connectivity = WatchConnectivityBridge.shared
    private let demoModeKey = "usesDemoData"
    private let healthKitConnectionKey = "hasRequestedHealthKit"

    init(service: any HealthDataServicing = HealthKitService(), snapshotStore: SnapshotStore = SnapshotStore()) {
        self.service = service
        self.snapshotStore = snapshotStore
        let demoMode = UserDefaults.standard.bool(forKey: demoModeKey)
        self.usesDemoData = demoMode
        self.snapshot = demoMode ? SampleData.snapshot : (snapshotStore.load() ?? AnalyticsEngine.makeSnapshot(samples: []))
        connectivity.onSnapshot = { [weak self] received in
            guard let self, !self.usesDemoData else { return }
            let hasNewerSnapshot = received.generatedAt > self.snapshot.generatedAt
            let fillsEmptySnapshot = !self.snapshot.analysis.hasData && received.analysis.hasData
            let replacesDataWithEmpty = self.snapshot.analysis.hasData && !received.analysis.hasData
            guard !replacesDataWithEmpty, hasNewerSnapshot || fillsEmptySnapshot else { return }
            self.apply(received, propagate: false)
        }
    }

    func loadCachedSnapshot() {
        if usesDemoData {
            snapshot = SampleData.snapshot
        } else if let cached = snapshotStore.load() {
            snapshot = cached
        }
    }

    @discardableResult
    func requestAccessAndRefresh(applyEmptyResultInDemo: Bool = false) async -> Bool {
        do {
            _ = try await service.requestAuthorization()
            UserDefaults.standard.set(true, forKey: healthKitConnectionKey)
            authorizationState = .authorized
            await refresh(applyEmptyResultInDemo: applyEmptyResultInDemo)
            return true
        } catch HealthServiceError.healthDataUnavailable {
            authorizationState = .unavailable
            presentError("このデバイスではHealthKitを利用できません。")
        } catch {
            authorizationState = .failed
            presentError("HealthKitへのアクセス許可を確認できませんでした。設定アプリで許可状態を確認してください。")
        }
        return false
    }

    func refreshIfStale(maximumAge: TimeInterval = 30 * 60) async {
        guard !usesDemoData, UserDefaults.standard.bool(forKey: healthKitConnectionKey), !isRefreshing else { return }
        loadCachedSnapshot()
        guard Date().timeIntervalSince(snapshot.generatedAt) >= maximumAge else { return }
        await refresh(preservingNonEmptySnapshotOnEmptyResult: true)
    }

    func refresh(preservingNonEmptySnapshotOnEmptyResult: Bool = false, applyEmptyResultInDemo: Bool = false) async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        let wasUsingDemoData = usesDemoData

        do {
            let fetchResult = try await HealthSnapshotBuilder.makeSnapshot(service: service)
            let refreshed = fetchResult.snapshot
            let preservedSnapshot: HRVSnapshot? = wasUsingDemoData ? snapshotStore.load() : snapshot
            let shouldUseCachedHRV = !refreshed.analysis.hasData && preservedSnapshot?.analysis.hasData == true &&
                (preservingNonEmptySnapshotOnEmptyResult || (wasUsingDemoData && applyEmptyResultInDemo))
            let finalSnapshot = shouldUseCachedHRV ? refreshed.preservingHRVAndFillingMissingMetrics(from: preservedSnapshot ?? snapshot, unavailableMetrics: fetchResult.unavailableMetrics) : refreshed
            let shouldKeepDemoData = wasUsingDemoData && !refreshed.analysis.hasData && !applyEmptyResultInDemo
            if !shouldKeepDemoData {
                apply(finalSnapshot)
            }
        } catch {
            presentError("HealthKitデータを読み込めませんでした。Apple Watchでの記録後にもう一度お試しください。")
        }
    }

    func apply(_ refreshed: HRVSnapshot, isDemoData: Bool = false, propagate: Bool = true) {
        withAnimation(stateAnimation) {
            snapshot = refreshed
            usesDemoData = isDemoData
            UserDefaults.standard.set(isDemoData, forKey: demoModeKey)
        }
        snapshotStore.save(refreshed)
        WidgetCenter.shared.reloadAllTimelines()
        if propagate {
            connectivity.send(snapshot: refreshed)
        }
    }

    func useDemoData() {
        withAnimation(stateAnimation) {
            snapshot = SampleData.snapshot
            usesDemoData = true
            UserDefaults.standard.set(true, forKey: demoModeKey)
        }
    }

    func disableDemoData() {
        usesDemoData = false
        UserDefaults.standard.set(false, forKey: demoModeKey)
        snapshot = snapshotStore.load() ?? AnalyticsEngine.makeSnapshot(samples: [])
    }

    func disableDemoDataAndConnect() async {
        let connected = await requestAccessAndRefresh(applyEmptyResultInDemo: true)
        if connected && usesDemoData {
            disableDemoData()
        }
    }

    private var stateAnimation: Animation? {
        UIAccessibility.isReduceMotionEnabled ? nil : .spring(response: 0.45, dampingFraction: 0.82)
    }

    private func presentError(_ message: String) {
        errorMessage = message
        showingError = true
    }
}
