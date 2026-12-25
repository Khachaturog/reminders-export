import XCTest
import Foundation
@testable import ExportCore

final class ExportCoreTests: XCTestCase {
    private let lists = [ReminderList(id: "1", title: "Библиотечка", source: "iCloud"), ReminderList(id: "2", title: "Дом", source: "Local"), ReminderList(id: "3", title: "Empty", source: "Local")]
    private var snapshot: ExportSnapshot {
        ExportSnapshot(lists: lists, reminders: [
            ReminderRecord(id: "a", listID: "1", title: "Дизайн, \"UI\"", notes: "Строка 1\nСтрока 2", url: "https://example.com/a?b=c&d=e"),
            ReminderRecord(id: "b", listID: "1", title: "=HYPERLINK(\"x\")", completed: true),
            ReminderRecord(id: "c", listID: "2", title: "Купить чай")
        ], exportedAt: Date(timeIntervalSince1970: 0))
    }
    func testListAndItemSelection() {
        let result = snapshot.selecting(listIDs: ["1", "3"], reminderIDs: ["a", "c"], includeCompleted: false)
        XCTAssertEqual(result.lists.map(\.id), ["1", "3"])
        XCTAssertEqual(result.reminders.map(\.id), ["a"])
    }
    func testCompletionAndEmptySelection() {
        XCTAssertEqual(snapshot.selecting(listIDs: ["1"], includeCompleted: false).reminders.map(\.id), ["a"])
        XCTAssertEqual(snapshot.selecting(listIDs: ["3"]).reminders.count, 0)
        XCTAssertEqual(snapshot.selecting(listIDs: []).lists.count, 0)
    }
    func testJSONRoundTrip() throws {
        let data = try ExportWriter.encode(snapshot, format: .json)
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(ExportSnapshot.self, from: data)
        XCTAssertEqual(decoded.lists, snapshot.lists)
        XCTAssertEqual(decoded.reminders, snapshot.reminders)
        XCTAssertEqual(decoded.schemaVersion, 1)
    }
    func testCSVQuotesUnicodeAndFormulaSafety() {
        let csv = ExportWriter.csv(snapshot)
        XCTAssertTrue(csv.hasPrefix("\u{FEFF}\"list_id\""))
        XCTAssertTrue(csv.contains("\"Дизайн, \"\"UI\"\"\""))
        XCTAssertTrue(csv.contains("\"Строка 1\nСтрока 2\""))
        XCTAssertTrue(csv.contains("\"'=HYPERLINK(\"\"x\"\")\""))
        XCTAssertTrue(csv.contains("\"https://example.com/a?b=c&d=e\""))
        XCTAssertTrue(csv.hasSuffix("\r\n"))
    }
    func testMarkdown() {
        let md = ExportWriter.markdown(snapshot)
        XCTAssertTrue(md.contains("## Библиотечка"))
        XCTAssertTrue(md.contains("- [x]"))
        XCTAssertTrue(md.contains("Строка 2"))
        XCTAssertTrue(md.contains("## Empty"))
    }
    func testDates() {
        let allDay = ReminderDate(DateComponents(year: 2027, month: 1, day: 2))
        XCTAssertTrue(allDay.allDay); XCTAssertEqual(allDay.localDate, "2027-01-02")
        let timed = ReminderDate(DateComponents(timeZone: TimeZone(identifier: "Europe/Moscow"), year: 2027, month: 1, day: 2, hour: 9, minute: 5))
        XCTAssertFalse(timed.allDay); XCTAssertEqual(timed.localDate, "2027-01-02T09:05:00"); XCTAssertEqual(timed.timezone, "Europe/Moscow")
    }
}
