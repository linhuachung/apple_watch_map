import XCTest
@testable import VietNavCore

/// Giới hạn tốc độ theo loại xe. Xe tải không được mượn số chung (thường là số của ô tô).
final class SpeedLimitTests: XCTestCase {
    func testMotorcycleUsesItsOwnTagFirst() {
        let tags = ["maxspeed": "60", "maxspeed:motorcycle": "50"]
        XCTAssertEqual(WarningProcessor.limit(from: tags, vehicle: .motorcycle), 50)
    }

    func testMotorcycleFallsBackToGenericSign() {
        XCTAssertEqual(WarningProcessor.limit(from: ["maxspeed": "40"], vehicle: .motorcycle), 40)
    }

    func testCarIgnoresMotorcycleTag() {
        let tags = ["maxspeed:motorcycle": "50", "maxspeed:motorcar": "80"]
        XCTAssertEqual(WarningProcessor.limit(from: tags, vehicle: .car), 80)
        XCTAssertNil(WarningProcessor.limit(from: ["maxspeed:motorcycle": "50"], vehicle: .car))
    }

    func testTruckWithoutOwnLimitShowsNoNumber() {
        XCTAssertNil(WarningProcessor.limit(from: ["maxspeed": "60"], vehicle: .truck))
        XCTAssertNil(WarningProcessor.limit(from: ["maxspeed": "60", "maxspeed:motorcar": "80"], vehicle: .truck))
    }

    func testTruckUsesHgvTag() {
        XCTAssertEqual(WarningProcessor.limit(from: ["maxspeed": "60", "maxspeed:hgv": "50"], vehicle: .truck), 50)
    }

    func testMphIsConvertedToKmh() {
        XCTAssertEqual(WarningProcessor.parseSpeed("30 mph"), 48)
        XCTAssertEqual(WarningProcessor.parseSpeed("50"), 50)
        XCTAssertNil(WarningProcessor.parseSpeed("none"))
        XCTAssertNil(WarningProcessor.parseSpeed(nil))
    }

    func testSpeedSignWithoutLimitForTruckIsDropped() throws {
        let json = #"{"type":"node","id":9,"lat":10.0,"lon":106.0,"tags":{"traffic_sign":"maxspeed","maxspeed":"60"}}"#
        let e = try JSONDecoder().decode(OverpassElement.self, from: Data(json.utf8))
        XCTAssertNil(WarningProcessor.classify(e, vehicle: .truck))
        XCTAssertEqual(WarningProcessor.classify(e, vehicle: .motorcycle)?.limit, 60)
        XCTAssertEqual(WarningProcessor.classify(e, vehicle: .motorcycle)?.kind, .speedSign)
    }
}
