import XCTest
@testable import HRVTrackerCore

final class HealthExportParserTests: XCTestCase {
    func testHealthExportBuildsSnapshotWithMetricsAndDeduplication() throws {
        let referenceDate = try XCTUnwrap(Self.exportDateFormatter.date(from: "2024-06-30 12:00:00 +0900"))
        let result = try HealthExportParser.parse(data: Data(Self.fixtureXML.utf8), referenceDate: referenceDate, calendar: Self.testCalendar)

        XCTAssertEqual(result.hrvSampleCount, 3)
        XCTAssertEqual(result.snapshot.analysis.sampleCount, 3)
        XCTAssertEqual(result.snapshot.analysis.latestMilliseconds, 61)
        XCTAssertEqual(result.snapshot.samples?.map(\.milliseconds), [52, 58, 61])
        XCTAssertEqual(result.snapshot.samples?.first?.sourceName, "Apple Watch")

        XCTAssertEqual(result.restingHeartRateCount, 2)
        XCTAssertEqual(result.snapshot.restingHeartRate, 55)
        XCTAssertEqual(result.snapshot.respiratoryRate, 13.5)
        XCTAssertNotNil(result.snapshot.respiratoryRateRecordedAt)

        XCTAssertEqual(result.snapshot.sleepHours ?? 0, 7.5, accuracy: 0.01)
        XCTAssertEqual(result.snapshot.sleepNights?.count, 1)
        XCTAssertEqual(result.snapshot.mindfulMinutes ?? 0, 20, accuracy: 0.01)
        XCTAssertEqual(result.snapshot.workoutMinutes7 ?? 0, 30, accuracy: 0.01)
        XCTAssertEqual(result.workoutCount, 2)
        XCTAssertEqual(result.snapshot.aggregationTimeZoneIdentifier, "Asia/Tokyo")
    }

    func testHealthExportIgnoresRespiratoryRateOlderThanFourteenDays() throws {
        let referenceDate = try XCTUnwrap(Self.exportDateFormatter.date(from: "2024-06-30 12:00:00 +0900"))
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <HealthData locale="ja_JP">
          <Record type="HKQuantityTypeIdentifierHeartRateVariabilitySDNN" sourceName="Apple Watch" unit="ms" startDate="2024-06-30 07:00:00 +0900" endDate="2024-06-30 07:00:00 +0900" value="61"/>
          <Record type="HKQuantityTypeIdentifierRespiratoryRate" sourceName="Apple Watch" unit="count/min" startDate="2024-06-01 06:30:00 +0900" endDate="2024-06-01 06:30:00 +0900" value="99"/>
        </HealthData>
        """
        let result = try HealthExportParser.parse(data: Data(xml.utf8), referenceDate: referenceDate, calendar: Self.testCalendar)
        XCTAssertNil(result.snapshot.respiratoryRate)
        XCTAssertNil(result.snapshot.respiratoryRateRecordedAt)
    }

    func testHealthExportRejectsNonHealthXML() {
        XCTAssertThrowsError(try HealthExportParser.parse(data: Data("<xml/>".utf8))) { error in
            XCTAssertEqual(error as? HealthExportImportError, .notHealthExport)
        }
    }

    func testHealthExportRejectsXMLWithoutHRV() {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <HealthData locale="ja_JP"><ExportDate value="2024-06-30 12:00:00 +0900"/></HealthData>
        """
        XCTAssertThrowsError(try HealthExportParser.parse(data: Data(xml.utf8))) { error in
            XCTAssertEqual(error as? HealthExportImportError, .noHRVSamples)
        }
    }

    func testHealthExportRejectsInvalidXML() {
        XCTAssertThrowsError(try HealthExportParser.parse(data: Data("<HealthData><Record".utf8))) { error in
            XCTAssertEqual(error as? HealthExportImportError, .invalidXML)
        }
    }

    private static let testCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo") ?? .current
        return calendar
    }()

    private static let exportDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        return formatter
    }()

    private static let fixtureXML = """
    <?xml version="1.0" encoding="UTF-8"?>
    <HealthData locale="ja_JP">
      <ExportDate value="2024-06-30 12:00:00 +0900"/>
      <Record type="HKQuantityTypeIdentifierHeartRateVariabilitySDNN" sourceName="Apple Watch" unit="ms" creationDate="2024-06-28 07:00:00 +0900" startDate="2024-06-28 07:00:00 +0900" endDate="2024-06-28 07:00:00 +0900" value="52"/>
      <Record type="HKQuantityTypeIdentifierHeartRateVariabilitySDNN" sourceName="Apple Watch" unit="ms" creationDate="2024-06-28 07:00:00 +0900" startDate="2024-06-28 07:00:00 +0900" endDate="2024-06-28 07:00:00 +0900" value="52"/>
      <Record type="HKQuantityTypeIdentifierHeartRateVariabilitySDNN" sourceName="Apple Watch" unit="ms" creationDate="2024-06-29 07:00:00 +0900" startDate="2024-06-29 07:00:00 +0900" endDate="2024-06-29 07:00:00 +0900" value="58"/>
      <Record type="HKQuantityTypeIdentifierHeartRateVariabilitySDNN" sourceName="Apple Watch" unit="ms" creationDate="2024-06-30 07:00:00 +0900" startDate="2024-06-30 07:00:00 +0900" endDate="2024-06-30 07:00:00 +0900" value="61"/>
      <Record type="HKQuantityTypeIdentifierRestingHeartRate" sourceName="Apple Watch" unit="count/min" startDate="2024-06-29 07:00:00 +0900" endDate="2024-06-29 07:00:00 +0900" value="57"/>
      <Record type="HKQuantityTypeIdentifierRestingHeartRate" sourceName="Apple Watch" unit="count/min" startDate="2024-06-30 07:00:00 +0900" endDate="2024-06-30 07:00:00 +0900" value="55"/>
      <Record type="HKQuantityTypeIdentifierRespiratoryRate" sourceName="Apple Watch" unit="count/min" startDate="2024-06-30 06:30:00 +0900" endDate="2024-06-30 06:30:00 +0900" value="13.5"/>
      <Record type="HKCategoryTypeIdentifierSleepAnalysis" sourceName="Apple Watch" startDate="2024-06-29 23:00:00 +0900" endDate="2024-06-30 06:30:00 +0900" value="HKCategoryValueSleepAnalysisAsleepCore"/>
      <Record type="HKCategoryTypeIdentifierMindfulSession" sourceName="HRVTracker" startDate="2024-06-29 20:00:00 +0900" endDate="2024-06-29 20:15:00 +0900" value="HKCategoryValueNotApplicable"/>
      <Record type="HKCategoryTypeIdentifierMindfulSession" sourceName="HRVTracker" startDate="2024-06-29 20:10:00 +0900" endDate="2024-06-29 20:20:00 +0900" value="HKCategoryValueNotApplicable"/>
      <Workout workoutActivityType="HKWorkoutActivityTypeRunning" duration="30" durationUnit="min" sourceName="Apple Watch" startDate="2024-06-29 18:00:00 +0900" endDate="2024-06-29 18:30:00 +0900"/>
      <Workout workoutActivityType="HKWorkoutActivityTypeRunning" duration="600" durationUnit="min" sourceName="Apple Watch" startDate="2024-06-01 18:00:00 +0900" endDate="2024-06-01 18:30:00 +0900"/>
    </HealthData>
    """
}
