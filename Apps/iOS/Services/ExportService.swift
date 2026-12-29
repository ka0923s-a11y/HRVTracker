import Foundation
import CoreTransferable
import UniformTypeIdentifiers
import HRVTrackerCore

struct CSVExportFile: Transferable {
    let snapshot: HRVSnapshot
    let isDemoData: Bool

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent(fileName(prefix: "HRVTracker-daily", snapshot: file.snapshot, isDemoData: file.isDemoData, extension: "csv"))
            try HRVExport.csv(snapshot: file.snapshot, isDemoData: file.isDemoData).write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }
}

private func fileName(prefix: String, snapshot: HRVSnapshot, isDemoData: Bool, `extension`: String) -> String {
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyyMMdd-HHmm"
    if let identifier = snapshot.aggregationTimeZoneIdentifier, let timeZone = TimeZone(identifier: identifier) {
        formatter.timeZone = timeZone
    }
    let demoPrefix = isDemoData ? "demo-" : ""
    return "\(demoPrefix)\(prefix)-\(formatter.string(from: snapshot.generatedAt)).\(`extension`)"
}

struct MeasurementCSVExportFile: Transferable {
    let snapshot: HRVSnapshot
    let isDemoData: Bool

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent(fileName(prefix: "HRVTracker-measurements", snapshot: file.snapshot, isDemoData: file.isDemoData, extension: "csv"))
            try HRVExport.measurementsCsv(snapshot: file.snapshot, isDemoData: file.isDemoData).write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }
}

struct MarkdownReportFile: Transferable {
    let snapshot: HRVSnapshot
    let isDemoData: Bool

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .utf8PlainText) { file in
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent(fileName(prefix: "HRVTracker-report", snapshot: file.snapshot, isDemoData: file.isDemoData, extension: "md"))
            try HRVExport.analysisMarkdown(snapshot: file.snapshot, isDemoData: file.isDemoData).write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }
}

enum ExportService {
    static func csvFile(snapshot: HRVSnapshot, isDemoData: Bool = false) -> CSVExportFile {
        CSVExportFile(snapshot: snapshot, isDemoData: isDemoData)
    }

    static func measurementCSVFile(snapshot: HRVSnapshot, isDemoData: Bool = false) -> MeasurementCSVExportFile {
        MeasurementCSVExportFile(snapshot: snapshot, isDemoData: isDemoData)
    }

    static func markdownReportFile(snapshot: HRVSnapshot, isDemoData: Bool = false) -> MarkdownReportFile {
        MarkdownReportFile(snapshot: snapshot, isDemoData: isDemoData)
    }
}
