import XCTest
@testable import VietNavCore

final class LanguageTests: XCTestCase {
    override func tearDown() {
        Lang.current = .vi
        super.tearDown()
    }

    func testVietnameseIsDefault() {
        XCTAssertEqual(Lang.current, .vi)
        XCTAssertEqual(tr("Xin chào", "Hello"), "Xin chào")
    }

    func testEnglishFormatting() {
        Lang.current = .en
        XCTAssertEqual(Fmt.distance(985), "1.0 km")
        XCTAssertEqual(Fmt.spokenDistance(985), "1 kilometer")
        XCTAssertEqual(Fmt.spokenDistance(450), "450 meters")
        XCTAssertEqual(Fmt.duration(3900), "1 h 5 min")
        XCTAssertEqual(Fmt.tons(2500), "2.5 t")
    }

    func testEnglishManeuverAndHazardText() {
        Lang.current = .en
        XCTAssertEqual(ManeuverKind.left.phrase, "Turn left")
        XCTAssertEqual(HazardKind.speedCamera.title, "Speed camera")
        XCTAssertEqual(VehicleType.motorcycle.title, "Motorbike")
    }

    func testSpeechCodes() {
        XCTAssertEqual(Lang.vi.speechCode, "vi-VN")
        XCTAssertEqual(Lang.en.speechCode, "en-US")
    }
}
