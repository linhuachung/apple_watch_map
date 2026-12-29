import XCTest
@testable import VietNavCore

final class StopQueueTests: XCTestCase {
    private func place(_ n: Int) -> Place {
        Place(name: "P\(n)", subtitle: "", lat: 10 + Double(n) / 1000, lon: 106)
    }

    func testKeepsOrderAndRejectsDuplicates() {
        var q = StopQueue()
        XCTAssertTrue(q.add(place(1)))
        XCTAssertTrue(q.add(place(2)))
        XCTAssertFalse(q.add(place(1)))
        XCTAssertEqual(q.stops.map(\.name), ["P1", "P2"])
    }

    func testLimit() {
        var q = StopQueue()
        for i in 0..<StopQueue.limit { XCTAssertTrue(q.add(place(i))) }
        XCTAssertTrue(q.isFull)
        XCTAssertFalse(q.add(place(99)))
        XCTAssertEqual(q.stops.count, StopQueue.limit)
    }

    func testRemove() {
        var q = StopQueue()
        q.add(place(1))
        q.add(place(2))
        q.remove(place(1))
        XCTAssertEqual(q.stops.map(\.name), ["P2"])
        XCTAssertFalse(q.contains(place(1)))
        q.remove(place(7))
        XCTAssertEqual(q.stops.count, 1)
    }
}
