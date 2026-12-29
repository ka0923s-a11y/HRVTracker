import Foundation
import CoreTransferable
import UniformTypeIdentifiers
import HRVTrackerCore

struct CSVExportFile: Transferable {
    let content: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent("HRVTracker-daily.csv")
            try file.content.write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }
}

struct MarkdownReportFile: Transferable {
    let content: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .utf8PlainText) { file in
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent("HRVTracker-report.md")
            try file.content.write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }
}

enum ExportService {
    static func csv(snapshot: HRVSnapshot, isDemoData: Bool = false) -> String {
        HRVExport.csv(snapshot: snapshot, isDemoData: isDemoData)
    }

    static func analysisMarkdown(snapshot: HRVSnapshot, isDemoData: Bool = false) -> String {
        HRVExport.analysisMarkdown(snapshot: snapshot, isDemoData: isDemoData)
    }

    static func csvFile(snapshot: HRVSnapshot, isDemoData: Bool = false) -> CSVExportFile {
        CSVExportFile(content: csv(snapshot: snapshot, isDemoData: isDemoData))
    }

    static func markdownReportFile(snapshot: HRVSnapshot, isDemoData: Bool = false) -> MarkdownReportFile {
        MarkdownReportFile(content: analysisMarkdown(snapshot: snapshot, isDemoData: isDemoData))
    }
}
