import XCTest
import CoreLocation
@testable import VietNavCore

final class RouteComparerTests: XCTestCase {
    private func route(_ path: RoutePath, duration: Double) -> NavRoute {
        NavRoute(path: path, steps: [], distance: path.length, duration: duration, providerName: "test")
    }

    /// Tuyến song song cách tuyến chính khoảng 550 m về phía đông.
    private func parallelPath() -> RoutePath {
        RoutePath(coordinates: (0...10).map { CLLocationCoordinate2D(latitude: 10.0 + Double($0) * 0.001, longitude: 106.005) })
    }

    func testOverlapOfIdenticalAndDistantPaths() {
        let main = northPath()
        let samples = main.sampled(from: 0, to: main.length, step: 200)
        XCTAssertEqual(RouteComparer.overlap(remaining: samples, with: main), 1, accuracy: 1e-9)
        XCTAssertEqual(RouteComparer.overlap(remaining: samples, with: parallelPath()), 0, accuracy: 1e-9)
    }

    func testSwitchesWhenAlternativeIsClearlyFaster() throws {
        let main = northPath()
        let candidates = [route(main, duration: 1200), route(parallelPath(), duration: 600)]
        let d = try XCTUnwrap(RouteComparer.decide(current: main, along: 0, candidates: candidates))
        XCTAssertEqual(d.savedSeconds, 600, accuracy: 1)
    }

    func testDoesNotSwitchForSmallSaving() {
        let main = northPath()
        let candidates = [route(main, duration: 1200), route(parallelPath(), duration: 1100)]
        XCTAssertNil(RouteComparer.decide(current: main, along: 0, candidates: candidates))
    }

    func testDoesNotSwitchWithoutLikeForLikeBaseline() {
        // Kết quả mới không có chính tuyến đang đi, nên không có mốc ETA cùng điều kiện giao thông để so.
        let main = northPath()
        XCTAssertNil(RouteComparer.decide(current: main, along: 0, candidates: [route(parallelPath(), duration: 100)]))
    }

    func testThresholdBoundaries() {
        let main = northPath()
        func switches(_ current: Double, _ alt: Double) -> Bool {
            RouteComparer.decide(current: main, along: 0,
                                 candidates: [route(main, duration: current), route(parallelPath(), duration: alt)]) != nil
        }
        XCTAssertTrue(switches(1200, 960), "tiết kiệm đúng 240 giây thì đổi")
        XCTAssertFalse(switches(1200, 961))
        XCTAssertTrue(switches(3000, 2700), "tiết kiệm đúng 10% thì đổi")
        XCTAssertFalse(switches(3000, 2701))
    }
}
