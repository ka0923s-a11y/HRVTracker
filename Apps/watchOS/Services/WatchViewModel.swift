import Foundation
import SwiftUI
import WidgetKit
import HRVTrackerCore
import HRVTrackerHealth

@MainActor
final class WatchViewModel: ObservableObject {
    private enum RetryAction {
        case refresh
        case mindfulSession(start: Date, end: Date)
    }

    @Published private(set) var snapshot: HRVSnapshot
    @Published var isRefreshing = false
    var reduceMotionEnabled = false
    @Published var errorMessage: String?
    @Published var errorTitle = "読み込みエラー"

    var canRetryFailedOperation: Bool { retryAction != nil }

    private let service: any HealthDataServicing
    private let snapshotStore: SnapshotStore
    private var retryAction: RetryAction?

    init(service: any HealthDataServicing = HealthKitService(), snapshotStore: SnapshotStore = SnapshotStore()) {
        self.service = service
        self.snapshotStore = snapshotStore
        self.snapshot = snapshotStore.loadDisplaySnapshot() ?? AnalyticsEngine.makeSnapshot(samples: [])
    }

    func loadCachedSnapshot() {
        if let cached = snapshotStore.loadDisplaySnapshot(), cached.generatedAt > snapshot.generatedAt {
            snapshot = cached
        }
    }

    func requestAccessAndRefresh() async {
        errorMessage = nil
        retryAction = .refresh
        do {
            _ = try await service.requestAuthorization()
            await refresh()
            if errorMessage == nil {
                retryAction = nil
            }
        } catch HealthServiceError.healthDataUnavailable {
            retryAction = nil
            errorTitle = "HealthKitを利用できません"
            errorMessage = "このデバイスではHealthKitを利用できません。"
        } catch {
            if isMissingHealthKitEntitlementError(error) {
                retryAction = nil
                errorTitle = "HealthKit署名を確認"
                errorMessage = "このWatchビルドにはHealthKit entitlementが有効な署名へ含まれていません。iPhone側では設定の「書き出しデータ取り込み」を利用できます。"
            } else {
                errorTitle = "HealthKitアクセスを確認"
                errorMessage = "HealthKitへのアクセスを確認できませんでした。iPhoneのヘルスケア設定を確認してください。"
            }
        }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let fetchResult = try await HealthSnapshotBuilder.makeSnapshot(service: service)
            let refreshed = fetchResult.snapshot
            apply(refreshed.fillingUnavailableMetrics(from: snapshot, unavailableMetrics: fetchResult.unavailableMetrics))
        } catch {
            retryAction = .refresh
            errorTitle = "読み込みエラー"
            errorMessage = "HRVデータを読み込めませんでした。Apple Watchの記録後にもう一度お試しください。"
        }
    }

    func recordMindfulSession(start: Date, end: Date) async -> Bool {
        do {
            try await service.recordMindfulSession(start: start, end: end)
            retryAction = nil
            errorMessage = nil
            return true
        } catch HealthServiceError.invalidMindfulSessionTime {
            retryAction = nil
            errorTitle = "保存エラー"
            errorMessage = "呼吸セッションの時刻が不正だったため保存しませんでした。もう一度実施してください。"
            return false
        } catch HealthServiceError.mindfulWritingUnsupported {
            retryAction = nil
            errorTitle = "保存エラー"
            errorMessage = "このデバイスでは呼吸セッションをHealthKitへ保存できません。"
            return false
        } catch {
            retryAction = .mindfulSession(start: start, end: end)
            errorTitle = "保存エラー"
            errorMessage = "呼吸セッションをHealthKitへ保存できませんでした。ヘルスケアの書き込み許可を確認してください。"
            return false
        }
    }

    func retryFailedOperation() async {
        guard let retryAction else {
            await requestAccessAndRefresh()
            return
        }
        switch retryAction {
        case .refresh:
            await requestAccessAndRefresh()
        case .mindfulSession(let start, let end):
            _ = await recordMindfulSession(start: start, end: end)
        }
    }

    private func apply(_ refreshed: HRVSnapshot) {
        let shouldReloadComplications = !refreshed.hasSameWidgetContent(as: snapshot)
        withAnimation(reduceMotionEnabled ? nil : .easeInOut(duration: 0.25)) {
            snapshot = refreshed
        }
        snapshotStore.save(refreshed)
        if shouldReloadComplications {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
