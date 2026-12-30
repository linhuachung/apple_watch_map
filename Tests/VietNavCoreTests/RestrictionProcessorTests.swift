import XCTest
import CoreLocation
@testable import VietNavCore

final class RestrictionProcessorTests: XCTestCase {
    private let alongPath: [(Double, Double)] = (0...10).map { (10.0 + Double($0) * 0.001, 106.0) }
    private let now = vn(2026, 12, 23, 10)

    private func run(_ elements: [OverpassElement], vehicle: VehicleType = .motorcycle, weight: Int = 5000,
                     rules: [RestrictionRule] = []) -> [RouteRestriction] {
        let path = northPath()
        return RestrictionProcessor.process(elements: elements, path: path, vehicle: vehicle, weightKg: weight,
                                            rules: rules, now: now, from: 0, to: path.length)
    }

    func testMotorcycleBanFromOSMConditionalTag() throws {
        let way = try wayElement(id: 1, tags: ["highway": "primary", "name": "Đường Thử",
                                               "motorcycle:conditional": "no @ (Mo-Fr 06:00-09:00)"],
                                 coords: alongPath)
        let out = run([way])
        XCTAssertEqual(out.count, 1)
        let r = try XCTUnwrap(out.first)
        XCTAssertEqual(r.kind, .vehicleBan)
        XCTAssertEqual(r.source, .osm)
        XCTAssertFalse(r.verified, "thẻ OSM chưa ai đối chiếu với văn bản")
        XCTAssertTrue(r.alertsByDefault, "vẫn phải hiện và đọc to")
        XCTAssertEqual(r.startAlong, 0, accuracy: 40)
        XCTAssertEqual(r.endAlong, northPath().length, accuracy: 40)
        XCTAssertTrue(r.schedule.isActive(at: at(monday, 7)))
    }

    func testBanForAnotherVehicleTypeIsIgnored() throws {
        let way = try wayElement(id: 2, tags: ["highway": "primary", "hgv:conditional": "no @ (Mo-Fr 06:00-09:00)"],
                                 coords: alongPath)
        XCTAssertTrue(run([way], vehicle: .car).isEmpty)
        XCTAssertTrue(run([way], vehicle: .motorcycle).isEmpty)
        XCTAssertEqual(run([way], vehicle: .truck, weight: 5000).count, 1)
    }

    func testCrossingRoadIsNotMistakenForTheRoute() throws {
        // Đường cắt ngang (đông-tây) đi qua giữa tuyến: không phải đoạn tuyến đang đi.
        let cross = try wayElement(id: 3, tags: ["highway": "primary", "motorcycle:conditional": "no @ (Mo-Fr 06:00-09:00)"],
                                   coords: [(10.005, 105.999), (10.005, 106.001)])
        XCTAssertTrue(run([cross]).isEmpty)
    }

    func testOneWayOnlyWarnsWhenGoingAgainstIt() throws {
        let tags = ["highway": "residential", "oneway:conditional": "yes @ (Mo-Fr 06:00-09:00)"]
        let sameDirection = try wayElement(id: 4, tags: tags, coords: alongPath)
        XCTAssertTrue(run([sameDirection]).isEmpty, "đi đúng chiều thì không có gì để báo")
        let opposite = try wayElement(id: 5, tags: tags, coords: alongPath.reversed())
        let out = run([opposite])
        XCTAssertEqual(out.count, 1)
        XCTAssertEqual(out.first?.kind, .oneWay)
    }

    func testBothSidesParkingBanGivesOneEntryWithUniqueId() throws {
        let way = try wayElement(id: 6, tags: ["highway": "primary",
                                               "parking:left:conditional": "no_parking @ (Mo-Fr 07:00-09:00)",
                                               "parking:right:conditional": "no_parking @ (Mo-Fr 07:00-09:00)"],
                                 coords: alongPath)
        let out = run([way])
        XCTAssertEqual(out.count, 1)
        XCTAssertEqual(Set(out.map(\.id)).count, out.count)
        XCTAssertEqual(out.first?.kind, .noParking)
    }

    func testRuleFileMatchesRoadByNormalizedName() throws {
        let rule = try decodeRule("""
        {"id":"nvl","city":"TP.HCM","roadNames":["Nguyễn Văn Linh"],"vehicles":["truck"],"minWeightKg":2501,
         "kind":"vehicleBan","windows":[{"days":[1,2,3,4,5,6,7],"from":"06:00","to":"08:00"}],
         "segment":null,"note":null,"sourceTitle":null,"sourceURL":null,"verified":false,
         "effectiveFrom":null,"expires":null}
        """)
        let way = try wayElement(id: 7, tags: ["highway": "trunk", "name": "Đại lộ Nguyễn Văn Linh"], coords: alongPath)
        let out = run([way], vehicle: .truck, weight: 5000, rules: [rule])
        XCTAssertEqual(out.count, 1)
        XCTAssertEqual(out.first?.source, .rules)
        XCTAssertEqual(out.first?.verified, false)
        XCTAssertEqual(out.first?.alertsByDefault, false, "luật chưa xác minh trong file theo công tắc Cài đặt")
        XCTAssertTrue(run([way], vehicle: .truck, weight: 2500, rules: [rule]).isEmpty, "dưới ngưỡng tải trọng")
        XCTAssertTrue(run([way], vehicle: .car, weight: 5000, rules: [rule]).isEmpty)
    }
}

// MARK: - Xe máy

final class MotorcycleRestrictionTests: XCTestCase {
    private let alongPath: [(Double, Double)] = (0...10).map { (10.0 + Double($0) * 0.001, 106.0) }
    private let now = vn(2026, 12, 21, 7)   // thứ Hai 07:00

    private func run(_ tags: [String: String], vehicle: VehicleType = .motorcycle) throws -> [RouteRestriction] {
        let way = try wayElement(id: 20, tags: tags, coords: alongPath)
        let path = northPath()
        return RestrictionProcessor.process(elements: [way], path: path, vehicle: vehicle, weightKg: 0,
                                            rules: [], now: now, from: 0, to: path.length)
    }

    func testMotorcycleSpecificTagBeatsGenericMotorVehicle() throws {
        // Cấm mô tô theo giờ nhưng cho phép xe cơ giới chung: khóa cụ thể của xe máy thắng.
        let out = try run(["highway": "primary",
                           "motorcycle:conditional": "no @ (Mo-Fr 06:00-09:00)",
                           "motor_vehicle:conditional": "no @ (Mo-Fr 22:00-23:00)"])
        XCTAssertEqual(out.count, 1)
        let r = try XCTUnwrap(out.first)
        XCTAssertTrue(r.schedule.isActive(at: vn(2026, 12, 21, 7)))
        XCTAssertFalse(r.schedule.isActive(at: vn(2026, 12, 21, 22, 30)))
    }

    func testGenericMotorVehicleBanAppliesToMotorcycleAndCar() throws {
        let tags = ["highway": "primary", "motor_vehicle:conditional": "no @ (Mo-Fr 06:00-09:00)"]
        XCTAssertEqual(try run(tags).count, 1)
        XCTAssertEqual(try run(tags, vehicle: .car).count, 1)
    }

    func testTruckOnlyBanDoesNotAffectMotorcycle() throws {
        XCTAssertTrue(try run(["highway": "primary", "hgv:conditional": "no @ (Mo-Fr 06:00-09:00)"]).isEmpty)
        XCTAssertTrue(try run(["highway": "primary", "goods:conditional": "no @ (Mo-Fr 06:00-09:00)"]).isEmpty)
    }

    func testMotorcycleBanIsNotActiveOutsideItsHours() throws {
        let r = try XCTUnwrap(try run(["highway": "primary", "motorcycle:conditional": "no @ (Mo-Fr 06:00-09:00)"]).first)
        XCTAssertFalse(r.schedule.isActive(at: vn(2026, 12, 21, 12)))
        XCTAssertFalse(r.schedule.isActive(at: vn(2026, 12, 26, 7)))   // thứ Bảy
    }
}
