import AppIntents
import Foundation
import HRVTrackerCore
import HRVTrackerHealth
import WidgetKit

struct RefreshHRVIntent: AppIntent {
    static var title: LocalizedStringResource = "HRVを更新"
    static var description = IntentDescription("HealthKitからHRVを読み込み、ウィジェット表示を更新します")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        let service = HealthKitService()
        let fetchResult = try await HealthSnapshotBuilder.makeSnapshot(service: service)
        let existing = SnapshotStore().loadDisplaySnapshot()
        let snapshot = existing.map {
            fetchResult.snapshot.fillingUnavailableMetrics(from: $0, unavailableMetrics: fetchResult.unavailableMetrics)
        } ?? fetchResult.snapshot
        SnapshotStore().save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
