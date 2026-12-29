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
    private let demoModeKey = "usesDemoData"
    private let healthKitConnectionKey = "hasRequestedHealthKit"

    init(service: any HealthDataServicing = HealthKitService(), snapshotStore: SnapshotStore = SnapshotStore()) {
        self.service = service
        self.snapshotStore = snapshotStore
        let demoMode = UserDefaults.standard.bool(forKey: demoModeKey)
        self.usesDemoData = demoMode
        self.snapshot = demoMode ? SampleData.snapshot : (snapshotStore.load() ?? AnalyticsEngine.makeSnapshot(samples: []))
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
            presentError("HealthKitへのアクセス許可を確認できませんでした。ヘルスケアアプリの共有設定でHRVTrackerの許可状態を確認してください。")
        }
        return false
    }

    func refreshIfStale(maximumAge: TimeInterval = 30 * 60) async {
        guard !usesDemoData, UserDefaults.standard.bool(forKey: healthKitConnectionKey), !isRefreshing else { return }
        if let storedGeneratedAt = snapshotStore.storedGeneratedAt(), storedGeneratedAt > snapshot.generatedAt {
            loadCachedSnapshot()
        }
        guard Date().timeIntervalSince(snapshot.generatedAt) >= maximumAge else { return }
        await refresh()
    }

    func refresh(applyEmptyResultInDemo: Bool = false) async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        let wasUsingDemoData = usesDemoData
        let snapshotAtRefreshStart = snapshot

        do {
            let fetchResult = try await HealthSnapshotBuilder.makeSnapshot(service: service)
            let refreshed = fetchResult.snapshot
            let cachedSnapshot: HRVSnapshot? = wasUsingDemoData ? snapshotStore.load() : snapshotAtRefreshStart
            let finalSnapshot = refreshed.fillingUnavailableMetrics(from: cachedSnapshot ?? refreshed, unavailableMetrics: fetchResult.unavailableMetrics)
            let shouldKeepDemoData = wasUsingDemoData && !refreshed.analysis.hasData && !applyEmptyResultInDemo
            if !shouldKeepDemoData {
                apply(finalSnapshot)
            }
        } catch {
            presentError("HealthKitデータを読み込めませんでした。Apple Watchでの記録後にもう一度お試しください。")
        }
    }

    func apply(_ refreshed: HRVSnapshot, isDemoData: Bool = false) {
        let previousSnapshot = snapshot
        withAnimation(stateAnimation) {
            snapshot = refreshed
            usesDemoData = isDemoData
            UserDefaults.standard.set(isDemoData, forKey: demoModeKey)
        }
        let shouldReloadWidgets = !refreshed.hasSameDisplayContent(as: previousSnapshot)
        snapshotStore.save(refreshed)
        if shouldReloadWidgets {
            WidgetCenter.shared.reloadAllTimelines()
        }
        updateScheduledMorningNotification(snapshot: refreshed, isDemoData: isDemoData)
    }

    func useDemoData() {
        withAnimation(stateAnimation) {
            snapshot = SampleData.snapshot
            usesDemoData = true
            UserDefaults.standard.set(true, forKey: demoModeKey)
        }
    }

    func clearCachedData() {
        snapshotStore.clear()
        if !usesDemoData {
            snapshot = AnalyticsEngine.makeSnapshot(samples: [])
            updateScheduledMorningNotification(snapshot: snapshot, isDemoData: false)
        }
        WidgetCenter.shared.reloadAllTimelines()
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


    private func updateScheduledMorningNotification(snapshot: HRVSnapshot, isDemoData: Bool) {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: "morningNotificationsEnabled") else { return }
        let hour = defaults.object(forKey: "morningNotificationHour") == nil ? 7 : defaults.integer(forKey: "morningNotificationHour")
        let minute = defaults.object(forKey: "morningNotificationMinute") == nil ? 15 : defaults.integer(forKey: "morningNotificationMinute")
        Task {
            await NotificationManager.scheduleMorningInsight(hour: hour, minute: minute, snapshot: snapshot, isDemoData: isDemoData, includeMetrics: defaults.bool(forKey: "morningNotificationIncludesMetrics"))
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
