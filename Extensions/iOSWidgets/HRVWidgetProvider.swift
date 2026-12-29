import WidgetKit
import HRVTrackerCore

struct HRVWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: HRVSnapshot
}

struct HRVWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> HRVWidgetEntry {
        HRVWidgetEntry(date: Date(), snapshot: SampleData.snapshot)
    }

    func getSnapshot(in context: Context, completion: @escaping (HRVWidgetEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HRVWidgetEntry>) -> Void) {
        let entry = currentEntry()
        let refreshInterval: TimeInterval = entry.snapshot.analysis.hasData ? 30 * 60 : 15 * 60
        let nextRefresh = Date().addingTimeInterval(refreshInterval)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func currentEntry() -> HRVWidgetEntry {
        HRVWidgetEntry(date: Date(), snapshot: SnapshotStore().load() ?? AnalyticsEngine.makeSnapshot(samples: []))
    }
}
