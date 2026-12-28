import XCTest
import CoreLocation
@testable import VietNavCore

final class GeoTests: XCTestCase {
    func testHaversineHanoiToHoChiMinh() {
        let hn = CLLocationCoordinate2D(latitude: 21.0285, longitude: 105.8542)
        let hcm = CLLocationCoordinate2D(latitude: 10.8231, longitude: 106.6297)
        XCTAssertEqual(Geo.distance(hn, hcm) / 1000, 1138, accuracy: 15)
    }

    func testBearingNorthAndEast() {
        let a = CLLocationCoordinate2D(latitude: 10, longitude: 106)
        XCTAssertEqual(Geo.bearing(a, CLLocationCoordinate2D(latitude: 11, longitude: 106)), 0, accuracy: 0.5)
        XCTAssertEqual(Geo.bearing(a, CLLocationCoordinate2D(latitude: 10, longitude: 107)), 90, accuracy: 0.5)
    }

    func testSignedDiffWrapsAround() {
        XCTAssertEqual(Geo.signedDiff(350, 10), 20, accuracy: 1e-9)
        XCTAssertEqual(Geo.signedDiff(10, 350), -20, accuracy: 1e-9)
        XCTAssertEqual(Geo.absDiff(0, 180), 180, accuracy: 1e-9)
    }

    func testDecodeGooglePolylineExample() {
        // Ví dụ trong tài liệu của Google: ba điểm (38.5,-120.2), (40.7,-120.95), (43.252,-126.453).
        let pts = Geo.decodePolyline("_p~iF~ps|U_ulLnnqC_mqNvxq`@")
        XCTAssertEqual(pts.count, 3)
        XCTAssertEqual(pts[0].latitude, 38.5, accuracy: 1e-5)
        XCTAssertEqual(pts[0].longitude, -120.2, accuracy: 1e-5)
        XCTAssertEqual(pts[2].latitude, 43.252, accuracy: 1e-5)
        XCTAssertEqual(pts[2].longitude, -126.453, accuracy: 1e-5)
    }

    func testRoutePathLengthAndProjection() {
        let path = northPath()
        XCTAssertEqual(path.length, 1112, accuracy: 15)
        // Điểm lệch sang đông khoảng 11 m, ở giữa tuyến.
        let p = CLLocationCoordinate2D(latitude: 10.005, longitude: 106.0001)
        let proj = path.nearest(p, hint: nil)
        XCTAssertEqual(proj.along, path.length / 2, accuracy: 15)
        XCTAssertEqual(proj.distance, 11, accuracy: 3)
    }

    func testCoordinateAtDistanceClampsToEnds() {
        let path = northPath()
        XCTAssertEqual(path.coordinate(atDistance: -50).latitude, 10.0, accuracy: 1e-6)
        XCTAssertEqual(path.coordinate(atDistance: 1e6).latitude, 10.01, accuracy: 1e-6)
    }
}
