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
        let shouldRefreshSoon = !entry.snapshot.analysis.hasData || entry.snapshot.latestMeasurementIsStale
        let refreshInterval: TimeInterval = shouldRefreshSoon ? 15 * 60 : 30 * 60
        let nextRefresh = Date().addingTimeInterval(refreshInterval)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func currentEntry() -> HRVWidgetEntry {
        HRVWidgetEntry(date: Date(), snapshot: SnapshotStore().loadDisplaySnapshot() ?? AnalyticsEngine.makeSnapshot(samples: []))
    }
}
