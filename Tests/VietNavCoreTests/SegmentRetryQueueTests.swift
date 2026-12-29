import XCTest
@testable import VietNavCore

final class SegmentRetryQueueTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    func testSegmentIsDueOnlyAfterDelay() {
        var q = SegmentRetryQueue()
        q.add(from: 3_000, to: 8_000, now: t0)

        XCTAssertNil(q.nextDue(now: t0.addingTimeInterval(29)))
        XCTAssertEqual(q.nextDue(now: t0.addingTimeInterval(30))?.from, 3_000)
        XCTAssertEqual(q.missingMeters, 5_000)
    }

    func testNearestSegmentFirst() {
        var q = SegmentRetryQueue()
        q.add(from: 8_000, to: 13_000, now: t0)
        q.add(from: 0, to: 3_000, now: t0)

        XCTAssertEqual(q.nextDue(now: t0.addingTimeInterval(30))?.from, 0)
    }

    func testPassedSegmentIsDropped() {
        var q = SegmentRetryQueue()
        q.add(from: 0, to: 3_000, now: t0)
        q.add(from: 3_000, to: 8_000, now: t0)

        q.drop(passed: 3_500)

        XCTAssertEqual(q.segments.map(\.from), [3_000])
    }

    func testSuccessRemovesSegment() throws {
        var q = SegmentRetryQueue()
        q.add(from: 0, to: 3_000, now: t0)

        q.succeed(try XCTUnwrap(q.nextDue(now: t0.addingTimeInterval(30))))

        XCTAssertEqual(q.missingMeters, 0)
        XCTAssertFalse(q.hasPending)
    }

    func testGivesUpAfterMaxAttemptsButStillReportsMissing() throws {
        var q = SegmentRetryQueue()
        q.add(from: 0, to: 3_000, now: t0)
        var now = t0

        for _ in 0..<SegmentRetryQueue.maxAttempts {
            now = now.addingTimeInterval(30)
            q.fail(try XCTUnwrap(q.nextDue(now: now)), now: now)
        }

        XCTAssertNil(q.nextDue(now: now.addingTimeInterval(3_600)))
        XCTAssertFalse(q.hasPending)
        XCTAssertEqual(q.missingMeters, 3_000)
    }
}
