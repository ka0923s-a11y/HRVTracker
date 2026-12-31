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
        case entitlementMissing
        case failed
    }

    @Published private(set) var snapshot: HRVSnapshot
    @Published private(set) var usesDemoData = false
    @Published private(set) var authorizationState: AuthorizationState = .unknown
    @Published var isRefreshing = false
    @Published private(set) var isImportingHealthExport = false
    @Published var errorMessage: String?
    @Published var errorTitle = "データを読み込めません"
    @Published var showingError = false

    private let service: any HealthDataServicing
    private let snapshotStore: SnapshotStore
    private var dataRevision = 0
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
        } else if let cached = snapshotStore.load(), cached.generatedAt > snapshot.generatedAt {
            snapshot = cached
            noteSnapshotMutation()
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
            presentError(title: "HealthKitを利用できません", message: "このデバイスではHealthKitを利用できません。")
        } catch {
            if isMissingHealthKitEntitlementError(error) {
                authorizationState = .entitlementMissing
                presentError(title: "HealthKit署名を確認", message: "このインストール済みビルドではHealthKit entitlementが有効な署名へ含まれていません。無料再署名では権限が外れることがあります。設定の「書き出しデータ取り込み」からexport.xmlを使うか、Xcode/署名済みビルドでインストールしてください。")
            } else {
                authorizationState = .failed
                presentError(title: "HealthKitアクセスを確認", message: "HealthKitへのアクセス許可を確認できませんでした。ヘルスケアアプリの共有設定でHRVTrackerの許可状態を確認してください。")
            }
        }
        return false
    }

    @discardableResult
    func importHealthExport(from url: URL) async throws -> HealthExportImportResult {
        guard !isImportingHealthExport else {
            throw HealthExportImportError.importInProgress
        }
        isImportingHealthExport = true
        defer { isImportingHealthExport = false }

        let accessingSecurityScope = url.startAccessingSecurityScopedResource()
        defer {
            if accessingSecurityScope {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let result = try await Task.detached(priority: .userInitiated) {
            try HealthExportParser.parse(at: url)
        }.value
        apply(result.snapshot)
        return result
    }

    func refreshIfStale(maximumAge: TimeInterval = 30 * 60) async {
        guard !usesDemoData, UserDefaults.standard.bool(forKey: healthKitConnectionKey), !isRefreshing else { return }
        if let storedGeneratedAt = snapshotStore.storedGeneratedAt(), storedGeneratedAt > snapshot.generatedAt {
            loadCachedSnapshot()
        }
        let refreshThreshold = snapshot.analysis.hasData ? maximumAge : min(maximumAge, 5 * 60)
        let timeZoneChanged = (snapshot.aggregationTimeZoneIdentifier ?? "") != TimeZone.current.identifier
        guard timeZoneChanged || Date().timeIntervalSince(snapshot.generatedAt) >= refreshThreshold else { return }
        await refresh()
    }

    func refresh(applyEmptyResultInDemo: Bool = false) async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        let wasUsingDemoData = usesDemoData
        let snapshotAtRefreshStart = snapshot
        let revisionAtRefreshStart = dataRevision

        do {
            let fetchResult = try await HealthSnapshotBuilder.makeSnapshot(service: service)
            let refreshed = fetchResult.snapshot
            let cachedSnapshot: HRVSnapshot? = wasUsingDemoData ? snapshotStore.load() : snapshotAtRefreshStart
            let finalSnapshot = refreshed.fillingUnavailableMetrics(from: cachedSnapshot ?? refreshed, unavailableMetrics: fetchResult.unavailableMetrics)
            let shouldKeepDemoData = wasUsingDemoData && !refreshed.analysis.hasData && !applyEmptyResultInDemo
            let shouldMergeImportedSnapshot = !wasUsingDemoData
                && snapshotAtRefreshStart.healthExportImportedAt != nil
                && snapshotAtRefreshStart.analysis.hasData
            guard dataRevision == revisionAtRefreshStart else { return }
            if !shouldKeepDemoData {
                if shouldMergeImportedSnapshot {
                    apply(finalSnapshot.mergingImportedMeasurements(with: snapshotAtRefreshStart, referenceDate: finalSnapshot.generatedAt))
                } else {
                    apply(finalSnapshot)
                }
            }
        } catch {
            guard dataRevision == revisionAtRefreshStart else { return }
            presentError(title: "データを読み込めません", message: "HealthKitデータを読み込めませんでした。次を確認して再試行してください。1. Apple Watchを装着してHRVが記録されるまで待つ 2. ヘルスケアアプリの共有設定でHRVTrackerの読み取りを確認する 3. iPhoneとApple Watchを通信可能な状態にする")
        }
    }

    func apply(_ refreshed: HRVSnapshot, isDemoData: Bool = false) {
        let previousSnapshot = snapshot
        withAnimation(stateAnimation) {
            snapshot = refreshed
            usesDemoData = isDemoData
            UserDefaults.standard.set(isDemoData, forKey: demoModeKey)
        }
        noteSnapshotMutation()
        guard !isDemoData else { return }
        let shouldReloadWidgets = !refreshed.hasSameWidgetContent(as: previousSnapshot)
        snapshotStore.save(refreshed)
        if shouldReloadWidgets {
            WidgetCenter.shared.reloadAllTimelines()
        }
        updateScheduledMorningNotification(snapshot: refreshed, isDemoData: isDemoData)
    }

    func snapshotForNotificationPreview() -> HRVSnapshot? {
        usesDemoData ? snapshotStore.load() : snapshot
    }

    func useDemoData() {
        withAnimation(stateAnimation) {
            snapshot = SampleData.snapshot
            usesDemoData = true
            UserDefaults.standard.set(true, forKey: demoModeKey)
        }
        noteSnapshotMutation()
    }

    func clearCachedData() {
        snapshotStore.clear()
        let emptySnapshot = AnalyticsEngine.makeSnapshot(samples: [])
        snapshot = emptySnapshot
        usesDemoData = false
        UserDefaults.standard.set(false, forKey: demoModeKey)
        noteSnapshotMutation()
        updateScheduledMorningNotification(snapshot: emptySnapshot, isDemoData: false)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func disableDemoData() {
        usesDemoData = false
        UserDefaults.standard.set(false, forKey: demoModeKey)
        snapshot = snapshotStore.load() ?? AnalyticsEngine.makeSnapshot(samples: [])
        noteSnapshotMutation()
    }

    func disableDemoDataAndConnect() async {
        let connected = await requestAccessAndRefresh(applyEmptyResultInDemo: true)
        if connected && usesDemoData {
            disableDemoData()
        }
    }


    private func noteSnapshotMutation() {
        dataRevision += 1
    }

    private func updateScheduledMorningNotification(snapshot: HRVSnapshot, isDemoData: Bool) {
        Task {
            await NotificationManager.refreshMorningInsight(snapshot: snapshot, isDemoData: isDemoData)
        }
    }

    private var stateAnimation: Animation? {
        UIAccessibility.isReduceMotionEnabled ? nil : .spring(response: 0.45, dampingFraction: 0.82)
    }

    private func presentError(title: String, message: String) {
        errorTitle = title
        errorMessage = message
        showingError = true
    }
}
