import XCTest
@testable import VietNavCore

final class RuleStoreTests: XCTestCase {
    func testNormalizeRoadNames() {
        XCTAssertEqual(RoadName.normalize("Đường Nguyễn Văn Linh"), "nguyen van linh")
        XCTAssertEqual(RoadName.normalize("Đại lộ Nguyễn Văn Linh"), "nguyen van linh")
        XCTAssertEqual(RoadName.normalize("Quốc lộ 50"), "ql50")
        XCTAssertEqual(RoadName.normalize("QL50"), "ql50")
        XCTAssertEqual(RoadName.normalize("QL 50"), "ql50")
        XCTAssertEqual(RoadName.normalize("Ngô Quyền"), "ngo quyen", "không được tước 'Ngô' như một tiền tố")
    }

    func testDayFormatterIsGregorianWhateverTheDeviceCalendar() {
        // Máy đặt lịch Phật (Thái) sẽ ra 2569 nếu formatter dùng lịch của máy.
        XCTAssertEqual(Fmt.dayFormatter.string(from: vn(2026, 12, 23, 10)), "2026-12-23")
        XCTAssertEqual(Fmt.clock(vn(2026, 12, 23, 7, 5)), "07:05")
    }

    func testRuleAppliesByVehicleWeightAndDate() throws {
        let rule = try decodeRule("""
        {"id":"t","city":"X","roadNames":["Nguyễn Văn Linh"],"vehicles":["truck"],"minWeightKg":2501,
         "kind":"vehicleBan","windows":[{"days":[1,2,3,4,5,6,7],"from":"06:00","to":"08:00"}],
         "segment":null,"note":null,"sourceTitle":null,"sourceURL":null,"verified":false,
         "effectiveFrom":"2020-05-09","expires":null}
        """)
        let now = vn(2026, 12, 23, 10)
        XCTAssertTrue(rule.appliesTo(.truck, weightKg: 5000, on: now))
        XCTAssertFalse(rule.appliesTo(.truck, weightKg: 2500, on: now), "dưới ngưỡng tải trọng")
        XCTAssertFalse(rule.appliesTo(.car, weightKg: 5000, on: now))
        XCTAssertFalse(rule.appliesTo(.truck, weightKg: 5000, on: vn(2020, 1, 1)), "chưa có hiệu lực")
        XCTAssertNotNil(rule.schedule)
    }

    func testExpiredRuleDoesNotApply() throws {
        let rule = try decodeRule("""
        {"id":"t","city":"X","roadNames":["A"],"vehicles":["car"],"minWeightKg":null,"kind":"vehicleBan",
         "windows":[{"days":[1],"from":"06:00","to":"08:00"}],"segment":null,"note":null,"sourceTitle":null,
         "sourceURL":null,"verified":true,"effectiveFrom":null,"expires":"2026-06-30"}
        """)
        XCTAssertFalse(rule.appliesTo(.car, weightKg: 0, on: vn(2026, 12, 23)))
        XCTAssertTrue(rule.appliesTo(.car, weightKg: 0, on: vn(2026, 6, 30)))
    }

    func testBundledRulesFileDecodesAndIsConsistent() throws {
        // data/restrictions.json nằm ở gốc repo: Tests/VietNavCoreTests/<file> -> lên ba cấp.
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("data/restrictions.json"))
        let file = try JSONDecoder().decode(RuleFile.self, from: data)
        XCTAssertFalse(file.rules.isEmpty)
        XCTAssertEqual(Set(file.rules.map(\.id)).count, file.rules.count, "mã luật phải duy nhất")
        for r in file.rules {
            XCTAssertNotNil(r.schedule, "luật \(r.id) có khung giờ không đọc được")
            XCTAssertFalse(r.roadNames.isEmpty)
            XCTAssertTrue(r.vehicles.allSatisfy { VehicleType(rawValue: $0) != nil }, "loại xe lạ trong \(r.id)")
            if r.verified { XCTAssertNotNil(r.sourceURL, "luật đã xác minh phải có nguồn: \(r.id)") }
        }
        // Bản gói trong app phải giống bản trên máy chủ.
        let bundled = try Data(contentsOf: root.appendingPathComponent("VietNavWatch/Resources/restrictions.json"))
        XCTAssertEqual(bundled, data, "data/restrictions.json và Resources/restrictions.json phải giống nhau")
    }

    func testDownloadedFileCannotClaimVerifiedOnItsOwn() throws {
        func file(_ ruleID: String) throws -> RuleFile {
            try JSONDecoder().decode(RuleFile.self, from: Data("""
            {"version":1,"updated":"2026-01-01",
             "rules":[{"id":"\(ruleID)","city":"X","roadNames":["A"],"vehicles":["car"],"kind":"vehicleBan",
                       "windows":[{"days":[1],"from":"06:00","to":"08:00"}],"sourceURL":"https://example.com","verified":true}],
             "zones":[{"id":"z-\(ruleID)","city":"X","title":"T","text":"N","verified":true}]}
            """.utf8))
        }
        let bundled = try file("a")

        let same = try file("a").trusting(onlyFrom: bundled)
        XCTAssertEqual(same.rules.first?.verified, true, "giống hệt bản gói thì giữ cờ")
        XCTAssertEqual(same.zones?.first?.verified, true)

        let foreign = try file("b").trusting(onlyFrom: bundled)
        XCTAssertEqual(foreign.rules.first?.verified, false)
        XCTAssertEqual(foreign.zones?.first?.verified, false)

        XCTAssertEqual(try file("a").trusting(onlyFrom: nil).rules.first?.verified, false)
    }

    func testNationalRoadPatternHasBothSpellings() {
        let v = OverpassClient.nationalRoadVariants("QL50")
        XCTAssertTrue(v.contains("Quốc lộ 50"))
        XCTAssertTrue(OverpassClient.nationalRoadVariants("Nguyễn Văn Linh").isEmpty)
    }

    func testNormalizeKeepsNamesThatLookLikePrefixes() {
        XCTAssertEqual(RoadName.normalize("Phố Huế"), "hue")
        XCTAssertEqual(RoadName.normalize("Phó Đức Chính"), "pho duc chinh", "'Phó' là họ trong tên đường, không phải loại đường")
        XCTAssertEqual(RoadName.normalize("Phổ Quang"), "pho quang")
    }

    func testNationalRoadVariantsWithLetterSuffix() {
        XCTAssertTrue(OverpassClient.nationalRoadVariants("QL1A").contains("Quốc lộ 1A"))
    }

    func testDistanceRoundingNeverShows1000Meters() {
        XCTAssertEqual(Fmt.distance(985), "1,0 km")
        XCTAssertEqual(Fmt.distance(420), "400 m")
        XCTAssertEqual(Fmt.spokenDistance(985), "1,0 ki lô mét")
        XCTAssertEqual(Fmt.spokenDistance(450), "450 mét")
    }
}
