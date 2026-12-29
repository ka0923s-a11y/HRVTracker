import Foundation
import HRVTrackerCore

enum ExportService {
    static func csv(snapshot: HRVSnapshot, isDemoData: Bool = false) -> String {
        HRVExport.csv(snapshot: snapshot, isDemoData: isDemoData)
    }

    static func analysisMarkdown(snapshot: HRVSnapshot, isDemoData: Bool = false) -> String {
        HRVExport.analysisMarkdown(snapshot: snapshot, isDemoData: isDemoData)
    }
}
