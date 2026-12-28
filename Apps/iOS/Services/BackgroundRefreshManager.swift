import Foundation
import BackgroundTasks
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
                let snapshot = try await HealthSnapshotBuilder.makeSnapshot(service: service)
                let existing = SnapshotStore().load()
                if snapshot.analysis.hasData || existing?.analysis.hasData != true {
                    SnapshotStore().save(snapshot)
                }
                await MainActor.run {
                    WidgetCenter.shared.reloadAllTimelines()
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
