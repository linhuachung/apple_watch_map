import XCTest
@testable import VietNavCore

final class TimeRulesTests: XCTestCase {
    func testWeekdayPeakHours() throws {
        let entries = ConditionalParser.parse("no @ (Mo-Fr 06:00-09:00,16:00-19:00)")
        XCTAssertEqual(entries.count, 1)
        let s = try XCTUnwrap(entries.first).schedule
        XCTAssertEqual(entries[0].value, "no")
        XCTAssertTrue(s.isActive(at: at(monday, 7)))
        XCTAssertTrue(s.isActive(at: at(monday, 16, 30)))
        XCTAssertFalse(s.isActive(at: at(monday, 9)), "giờ kết thúc không tính")
        XCTAssertFalse(s.isActive(at: at(monday, 12)))
        XCTAssertFalse(s.isActive(at: at(saturday, 7)))
    }

    func testOvernightWindowSpansMidnight() {
        // Chủ nhật 22:00 đến 06:00 sáng thứ Hai.
        let s = Schedule(windows: [TimeWindow(days: [7], start: 22 * 60, end: 6 * 60)])
        XCTAssertTrue(s.isActive(at: at(sunday, 23)))
        XCTAssertTrue(s.isActive(at: at(monday, 5)), "sau nửa đêm vẫn thuộc cửa sổ của Chủ nhật")
        XCTAssertFalse(s.isActive(at: at(monday, 7)))
        XCTAssertFalse(s.isActive(at: at(saturday, 5)), "sáng thứ Bảy không thuộc cửa sổ của Chủ nhật")
    }

    func testUnsupportedConditionsAreIgnoredNotGuessed() {
        XCTAssertTrue(ConditionalParser.parse("no @ (weight>3.5)").isEmpty, "không được đọc 'weight' thành thứ Tư")
        XCTAssertTrue(ConditionalParser.parse("no @ (sunrise-sunset)").isEmpty)
        XCTAssertTrue(ConditionalParser.parse("no @ (wet)").isEmpty)
        XCTAssertTrue(ConditionalParser.parse("garbage").isEmpty)
    }

    func testPublicHolidayClauseIsSkipped() throws {
        let entries = ConditionalParser.parse("no @ (Mo-Fr 06:00-09:00; PH off)")
        let s = try XCTUnwrap(entries.first).schedule
        XCTAssertTrue(s.isActive(at: at(monday, 7)))
    }

    func testDaysWithoutTimeMeansWholeDay() throws {
        let s = try XCTUnwrap(ConditionalParser.parseCondition("Sa,Su"))
        XCTAssertTrue(s.isActive(at: at(saturday, 3)))
        XCTAssertFalse(s.isActive(at: at(monday, 3)))
    }

    func testSummaryText() throws {
        let s = try XCTUnwrap(ConditionalParser.parseCondition("Mo-Fr 06:00-09:00"))
        XCTAssertEqual(s.summary, "06:00–09:00 · T2–T6")
    }

    func testMinutesParsing() {
        XCTAssertEqual(ConditionalParser.minutes("06:30"), 390)
        XCTAssertEqual(ConditionalParser.minutes("24:00"), 1440)
        XCTAssertNil(ConditionalParser.minutes("25:00"))
        XCTAssertNil(ConditionalParser.minutes("6"))
    }

    func testMinutesRejectsPastMidnight() {
        XCTAssertNil(ConditionalParser.minutes("24:30"))
        XCTAssertEqual(ConditionalParser.minutes("00:00"), 0)
    }

    func testActiveEndReportsEndOfCurrentWindow() {
        let s = Schedule(windows: [TimeWindow(days: [1, 2, 3, 4, 5], start: 6 * 60, end: 9 * 60),
                                   TimeWindow(days: [1, 2, 3, 4, 5], start: 16 * 60, end: 19 * 60)])
        XCTAssertEqual(s.activeEnd(at: at(monday, 7)), "09:00")
        XCTAssertEqual(s.activeEnd(at: at(monday, 17)), "19:00")
        XCTAssertNil(s.activeEnd(at: at(monday, 12)))
    }
}
