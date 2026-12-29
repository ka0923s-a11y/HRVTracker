import Foundation
@preconcurrency import BackgroundTasks
import HRVTrackerCore
import HRVTrackerHealth
import WidgetKit

enum BackgroundRefreshManager {
    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: HRVConstants.backgroundRefreshIdentifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handle(refreshTask)
        }
    }

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: HRVConstants.backgroundRefreshIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 3 * 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func handle(_ task: BGAppRefreshTask) {
        schedule()
        let refreshOperation = Task {
            do {
                let service = HealthKitService()
                let fetchResult = try await HealthSnapshotBuilder.makeSnapshot(service: service)
                let snapshot = fetchResult.snapshot
                let existing = SnapshotStore().load()
                let finalSnapshot = existing.map {
                    snapshot.fillingUnavailableMetrics(from: $0, unavailableMetrics: fetchResult.unavailableMetrics)
                } ?? snapshot
                let shouldReloadWidgets = existing.map { !finalSnapshot.hasSameDisplayContent(as: $0) } ?? true
                SnapshotStore().save(finalSnapshot)
                await NotificationManager.refreshMorningInsight(snapshot: finalSnapshot, isDemoData: false)
                if shouldReloadWidgets {
                    await MainActor.run {
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                }
                task.setTaskCompleted(success: true)
            } catch {
                task.setTaskCompleted(success: false)
            }
        }
        task.expirationHandler = {
            refreshOperation.cancel()
        }
    }
}
