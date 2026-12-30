import XCTest
@testable import VietNavCore

final class PhoneLinkTests: XCTestCase {
    private func place(_ text: String) -> Place? {
        if case .place(let p)? = SharedMapLink.parse(text) { return p }
        return nil
    }

    func testMessageRoundTrip() throws {
        let p = Place(name: "Chợ A", subtitle: "Quận 1", lat: 10.5, lon: 106.5)
        let sent = Date(timeIntervalSince1970: 1_000_000)

        let decoded = try XCTUnwrap(DestinationMessage.decode(DestinationMessage.encode(p, sentAt: sent)))

        XCTAssertEqual(decoded.place, p)
        XCTAssertEqual(decoded.sentAt, sent)
    }

    func testBadMessageIsRejected() {
        XCTAssertNil(DestinationMessage.decode([:]))
        XCTAssertNil(DestinationMessage.decode(["v": 1, "name": "X", "lat": 200.0, "lon": 1.0, "sentAt": 1.0]))
    }

    func testPlainCoordinates() {
        XCTAssertEqual(place("10.7769, 106.7009")?.lat, 10.7769)
        XCTAssertNil(SharedMapLink.parse("12, 34"))
        XCTAssertNil(SharedMapLink.parse("Chợ Bến Thành"))
    }

    func testPinCoordinateWinsOverMapCentre() {
        let p = place("https://www.google.com/maps/place/Cho+Ben+Thanh/@10.7000,106.6000,17z/data=!3m1!4b1!3d10.7725!4d106.6980")

        XCTAssertEqual(p?.lat, 10.7725)
        XCTAssertEqual(p?.lon, 106.6980)
        XCTAssertEqual(p?.name, "Cho Ben Thanh")
    }

    func testQueryParameterCoordinates() {
        XCTAssertEqual(place("https://maps.google.com/?q=10.1,106.2")?.lon, 106.2)
        XCTAssertEqual(place("https://www.google.com/maps/dir/?api=1&destination=10.3,106.4")?.lat, 10.3)
    }

    func testDirectionsPathUsesLastPoint() {
        XCTAssertEqual(place("https://www.google.com/maps/dir/10.1,106.1/10.9,106.9")?.lat, 10.9)
    }

    /// Điểm đến là tên: không được gửi nhầm điểm xuất phát làm đích.
    func testDirectionsToNamedPlaceBecomesQueryNotOrigin() {
        XCTAssertEqual(SharedMapLink.parse("https://www.google.com/maps/dir/10.1,106.1/Cho+Ben+Thanh"),
                       .query("Cho Ben Thanh"))
        XCTAssertEqual(SharedMapLink.parse("https://www.google.com/maps/dir/10.1,106.1/Cho+Ben+Thanh/@10.7,106.6,14z"),
                       .query("Cho Ben Thanh"))
    }

    func testDirectionsIgnoreMapCentreAfterLastStop() {
        XCTAssertEqual(place("https://www.google.com/maps/dir/10.1,106.1/10.9,106.9/@10.5,106.5,12z")?.lat, 10.9)
    }

    func testAppleMapsKeepsName() {
        let p = place("https://maps.apple.com/?ll=10.5,106.5&q=Nha+Ban")

        XCTAssertEqual(p?.name, "Nha Ban")
        XCTAssertEqual(p?.lat, 10.5)
    }

    func testNameOnlyBecomesQuery() {
        XCTAssertEqual(SharedMapLink.parse("https://www.google.com.vn/maps?q=Ho+Guom"), .query("Ho Guom"))
    }

    func testTextBeforeLinkAndGeoScheme() {
        XCTAssertEqual(place("Nhà bạn https://maps.google.com/?q=10.1,106.2")?.lat, 10.1)
        XCTAssertEqual(place("geo:10.4,106.4?z=17")?.lon, 106.4)
    }

    func testShortAndForeignLinks() throws {
        let short = try XCTUnwrap(URL(string: "https://maps.app.goo.gl/abc123"))

        XCTAssertTrue(SharedMapLink.isShortLink(short))
        XCTAssertNil(SharedMapLink.parse(short.absoluteString))
        XCTAssertNil(SharedMapLink.parse("https://google.evil.example/?q=10.1,106.2"))
        XCTAssertNil(SharedMapLink.parse("https://example.com/?q=10.1,106.2"))
    }
}
