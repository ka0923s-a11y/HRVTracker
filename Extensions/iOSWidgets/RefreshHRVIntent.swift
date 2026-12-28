import AppIntents
import Foundation
import HRVTrackerCore
import HRVTrackerHealth

struct RefreshHRVIntent: AppIntent {
    static var title: LocalizedStringResource = "HRVを更新"
    static var description = IntentDescription("HealthKitからHRVを読み込み、ウィジェット表示を更新します")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        let service = HealthKitService()
        let samples = try await service.fetchHRVSamples(days: 180)
        let resting = try? await service.latestRestingHeartRate()
        let respiratory = try? await service.latestRespiratoryRate()
        let sleep = try? await service.sleepHoursLastNight()
        let mindful = try? await service.mindfulMinutes(days: 7)
        let snapshot = AnalyticsEngine.makeSnapshot(
            samples: samples,
            restingHeartRate: resting,
            respiratoryRate: respiratory,
            sleepHours: sleep,
            mindfulMinutes: mindful
        )
        SnapshotStore().save(snapshot)
        return .result()
    }
}
