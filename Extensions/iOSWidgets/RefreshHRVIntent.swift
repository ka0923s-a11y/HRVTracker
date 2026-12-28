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
        let snapshot = try await HealthSnapshotBuilder.makeSnapshot(service: service)
        let existing = SnapshotStore().load()
        if snapshot.analysis.hasData || existing?.analysis.hasData != true {
            SnapshotStore().save(snapshot)
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
