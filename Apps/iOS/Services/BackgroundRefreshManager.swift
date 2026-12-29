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
        let defaults = UserDefaults.standard
        let hour = defaults.object(forKey: "morningNotificationHour") == nil ? 7 : defaults.integer(forKey: "morningNotificationHour")
        let minute = defaults.object(forKey: "morningNotificationMinute") == nil ? 15 : defaults.integer(forKey: "morningNotificationMinute")
        let desiredBeginDate = BackgroundRefreshPlanner.nextRefreshDate(
            now: Date(),
            notificationEnabled: defaults.bool(forKey: "morningNotificationsEnabled"),
            notificationHour: hour,
            notificationMinute: minute
        )
        BGTaskScheduler.shared.getPendingTaskRequests { requests in
            if let existing = requests.first(where: { $0.identifier == HRVConstants.backgroundRefreshIdentifier }),
               let existingBeginDate = existing.earliestBeginDate,
               existingBeginDate <= desiredBeginDate {
                return
            }
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: HRVConstants.backgroundRefreshIdentifier)
            let request = BGAppRefreshTaskRequest(identifier: HRVConstants.backgroundRefreshIdentifier)
            request.earliestBeginDate = desiredBeginDate
            try? BGTaskScheduler.shared.submit(request)
        }
    }

    private static func handle(_ task: BGAppRefreshTask) {
        schedule()
        let completionState = BackgroundTaskCompletionState()
        let refreshOperation = Task {
            do {
                let service = HealthKitService()
                let fetchResult = try await HealthSnapshotBuilder.makeSnapshot(service: service)
                let snapshot = fetchResult.snapshot
                let existing = SnapshotStore().loadDisplaySnapshot()
                let finalSnapshot = existing.map {
                    snapshot.fillingUnavailableMetrics(from: $0, unavailableMetrics: fetchResult.unavailableMetrics)
                } ?? snapshot
                let shouldReloadWidgets = existing.map { !finalSnapshot.hasSameWidgetContent(as: $0) } ?? true
                SnapshotStore().save(finalSnapshot)
                await NotificationManager.refreshMorningInsight(snapshot: finalSnapshot, isDemoData: false)
                if shouldReloadWidgets {
                    await MainActor.run {
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                }
                completionState.complete(task, success: true)
            } catch {
                completionState.complete(task, success: false)
            }
        }
        task.expirationHandler = {
            refreshOperation.cancel()
            completionState.complete(task, success: false)
        }
    }
}

private final class BackgroundTaskCompletionState: @unchecked Sendable {
    private let lock = NSLock()
    private var completed = false

    func complete(_ task: BGAppRefreshTask, success: Bool) {
        lock.lock()
        defer { lock.unlock() }
        guard !completed else { return }
        completed = true
        task.setTaskCompleted(success: success)
    }
}
