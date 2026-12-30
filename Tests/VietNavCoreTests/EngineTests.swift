import XCTest
import CoreLocation
@testable import VietNavCore

/// NavigationEngine và WarningEngine thật, chạy với vị trí giả, giọng nói giả và cài đặt giả.
@MainActor
final class NavigationEngineTests: XCTestCase {
    /// B3: lệch tuyến thì cảnh báo tạm ngừng (xóa biển giới hạn, quá tốc độ, banner); về tuyến thì bật lại.
    func testOffRouteSuspendsWarningsAndReturningResumesThem() async throws {
        // Đoạn đường có giới hạn 50 km/h dọc cả tuyến, do nguồn dữ liệu giả trả về qua đường nạp thật của engine.
        let limit = try wayElement(id: 1, tags: ["highway": "primary", "maxspeed": "50"], coords: northCoords)
        let rig = EngineRig(data: FakeHazardData(elements: [limit]))
        rig.nav.start(route: fakeRoute(), destination: fakeDestination)
        await rig.warnings.loadTask?.value

        // Đang trên tuyến, chạy 80 km/h: có biển 50 và đang quá tốc độ.
        rig.nav.update(onRoute(300, speedKmh: 80))
        XCTAssertEqual(rig.warnings.currentLimit, 50)
        XCTAssertTrue(rig.warnings.speeding)
        XCTAssertFalse(rig.warnings.suspended)

        // Một lần đo lệch chưa đủ để kết luận (có thể là GPS nhảy).
        rig.nav.update(offRoute(300, speedKmh: 80))
        XCTAssertFalse(rig.warnings.suspended)
        XCTAssertEqual(rig.warnings.currentLimit, 50)

        // Lần hai liên tiếp thì xác nhận lệch tuyến: gỡ biển, trạng thái quá tốc độ và banner.
        rig.nav.update(offRoute(300, speedKmh: 80))
        XCTAssertTrue(rig.warnings.suspended)
        XCTAssertNil(rig.warnings.currentLimit)
        XCTAssertFalse(rig.warnings.speeding)
        XCTAssertNil(rig.warnings.banner)
        XCTAssertNotNil(rig.nav.notice, "phải báo lệch tuyến trên màn hình")

        // Về lại tuyến thì cảnh báo hiện lại và thông báo "lệch tuyến" mất đi.
        rig.nav.update(onRoute(330, speedKmh: 80))
        XCTAssertFalse(rig.warnings.suspended)
        XCTAssertEqual(rig.warnings.currentLimit, 50)
        XCTAssertTrue(rig.warnings.speeding)
        XCTAssertNil(rig.nav.notice)
    }

    func testStopClearsEverything() async throws {
        let limit = try wayElement(id: 1, tags: ["highway": "primary", "maxspeed": "50"], coords: northCoords)
        let rig = EngineRig(data: FakeHazardData(elements: [limit]))
        rig.nav.start(route: fakeRoute(), destination: fakeDestination)
        await rig.warnings.loadTask?.value
        rig.nav.update(onRoute(300))
        XCTAssertEqual(rig.nav.state, .navigating)

        rig.nav.stop()

        XCTAssertEqual(rig.nav.state, .idle)
        XCTAssertNil(rig.warnings.currentLimit)
        XCTAssertNil(rig.nav.route)
        XCTAssertEqual(rig.voice.stopCount, 1)
    }

    func testPositionsAreIgnoredWhenNotNavigating() {
        let rig = EngineRig()
        rig.nav.update(onRoute(300))
        XCTAssertEqual(rig.nav.state, .idle)
        XCTAssertEqual(rig.nav.tick, 0)
    }

    /// Lời rẽ đọc trước cảnh báo cùng nhịp: cảnh báo gặp giọng bận, không bị đánh dấu là đã báo, và được đọc ở lần sau.
    func testTurnPromptDoesNotSwallowAWarningInTheSameTick() async throws {
        let savedLang = Lang.current
        Lang.current = .vi
        defer { Lang.current = savedLang }
        let rig = EngineRig()
        rig.voice.speakMakesBusy = true      // như bản thật: vừa đọc lời rẽ là giọng bận
        rig.nav.start(route: fakeRoute(turn: (kind: .right, at: 400)), destination: fakeDestination)
        await rig.warnings.loadTask?.value
        rig.warnings.merge([cameraHazard(along: 400)], [], [])
        rig.voice.busy = false               // lời "Bắt đầu dẫn đường" vừa đọc xong

        rig.nav.update(onRoute(330))         // cách chỗ rẽ 70 m (ngưỡng 80 m) và camera 70 m (trong tầm 450 m)

        XCTAssertTrue(rig.voice.spoken.contains { $0.contains("Sau") }, "lời rẽ phải được đọc: \(rig.voice.spoken)")
        XCTAssertTrue(rig.voice.alerts.isEmpty, "cảnh báo phải nhường, không đọc chen vào lời rẽ")

        rig.voice.busy = false               // lời rẽ đọc xong
        rig.nav.update(onRoute(335))

        XCTAssertEqual(rig.voice.alerts.count, 1, "cảnh báo chưa bị đánh dấu là đã báo nên được đọc ở lần sau")
    }

    func testArrivalIsAnnouncedOnceNearTheEnd() async throws {
        let rig = EngineRig()
        rig.nav.start(route: fakeRoute(), destination: fakeDestination)
        await rig.warnings.loadTask?.value

        rig.nav.update(onRoute(northPath().length - 10))

        XCTAssertEqual(rig.nav.state, .arrived)
        XCTAssertTrue(rig.voice.haptics.contains(.arrive))
    }
}

@MainActor
final class WarningEngineTests: XCTestCase {
    private func withVietnamese(_ body: () throws -> Void) rethrows {
        let saved = Lang.current
        Lang.current = .vi
        defer { Lang.current = saved }
        try body()
    }

    // MARK: B4: giọng bận khi còn dưới 30 m

    func testBusyVoiceWithin30mGivesExactlyOneHapticAndMarksTheAlert() {
        let rig = EngineRig()
        rig.warnings.merge([cameraHazard(along: 500)], [], [])
        rig.voice.busy = true

        // Còn 100 m: chưa đến lúc bỏ cuộc, giọng sẽ được thử lại ở lần cập nhật sau. Chưa rung, chưa đọc.
        rig.warnings.update(along: 400, speedKmh: 30)
        XCTAssertTrue(rig.voice.haptics.isEmpty)
        XCTAssertTrue(rig.voice.alerts.isEmpty)

        // Còn 25 m mà giọng vẫn bận: rung đúng một lần thay cho lời nói.
        rig.warnings.update(along: 475, speedKmh: 30)
        XCTAssertEqual(rig.voice.haptics, [.warning])

        // Các lần cập nhật sau không rung thêm (đã đánh dấu là đã báo).
        rig.warnings.update(along: 485, speedKmh: 30)
        rig.warnings.update(along: 495, speedKmh: 30)
        XCTAssertEqual(rig.voice.haptics, [.warning])

        // Giọng hết bận thì cũng không đọc muộn, vì xe đã gần như tới điểm đó.
        rig.voice.busy = false
        rig.warnings.update(along: 499, speedKmh: 30)
        XCTAssertTrue(rig.voice.alerts.isEmpty)
        XCTAssertEqual(rig.voice.haptics, [.warning])
    }

    func testFreeVoiceSpeaksTheCameraOnceWithOneHaptic() {
        let rig = EngineRig()
        rig.warnings.merge([cameraHazard(along: 500)], [], [])

        rig.warnings.update(along: 400, speedKmh: 30)
        rig.warnings.update(along: 420, speedKmh: 30)
        rig.warnings.update(along: 440, speedKmh: 30)

        XCTAssertEqual(rig.voice.alerts.count, 1)
        XCTAssertEqual(rig.voice.alerts.first?.important, true)
        XCTAssertEqual(rig.voice.haptics, [.warning])
    }

    func testBusyVoiceFarAwayRetriesAndSpeaksWhenFree() {
        let rig = EngineRig()
        rig.warnings.merge([cameraHazard(along: 500)], [], [])
        rig.voice.busy = true
        rig.warnings.update(along: 100, speedKmh: 30)   // 400 m: trong tầm 450 m nhưng giọng bận
        rig.voice.busy = false

        rig.warnings.update(along: 120, speedKmh: 30)

        XCTAssertEqual(rig.voice.alerts.count, 1, "còn xa thì phải thử lại, không bỏ")
    }

    // MARK: H1: nhiều hạn chế cùng trong tầm

    /// Luật trong file chưa xác minh (im theo mặc định) nằm trước, cùng đoạn với thẻ cấm OSM: lệnh cấm OSM không được bị che.
    func testUnverifiedRuleDoesNotMaskAnOSMVehicleBan() throws {
        try withVietnamese {
            let rig = EngineRig()
            rig.warnings.merge([], [], [
                fakeRestriction(id: "rule-x", source: .rules, verified: false, start: 50, end: 600),
                fakeRestriction(id: "osm-ban", source: .osm, verified: false, start: 100, end: 600),
            ])

            rig.warnings.update(along: 300, speedKmh: 30)    // cả hai đều d = 0

            let banner = try XCTUnwrap(rig.warnings.banner)
            XCTAssertEqual(banner.id, "rosm-ban")
            XCTAssertEqual(banner.severity, .danger)
            XCTAssertEqual(banner.sourceNote, "Từ OSM, chưa đối chiếu")
            // Lệnh cấm OSM được đọc to (quan trọng), luật chưa xác minh vẫn im lặng.
            XCTAssertEqual(rig.voice.alerts.count, 1)
            XCTAssertEqual(rig.voice.alerts.first?.important, true)
        }
    }

    func testParkingBanDoesNotMaskAVehicleBan() throws {
        let rig = EngineRig()
        rig.warnings.merge([], [], [
            fakeRestriction(id: "osm-park", kind: .noParking, source: .osm, start: 20, end: 600),
            fakeRestriction(id: "osm-ban", kind: .vehicleBan, source: .osm, start: 100, end: 600),
        ])

        rig.warnings.update(along: 300, speedKmh: 30)

        XCTAssertEqual(try XCTUnwrap(rig.warnings.banner).restrictionKind, .vehicleBan)
        XCTAssertEqual(rig.voice.alerts.count, 1, "cấm đỗ không bao giờ đọc to")
    }

    func testEveryRestrictionInRangeIsAnnouncedAndTheNearestIsShown() throws {
        let rig = EngineRig()
        rig.warnings.merge([], [], [
            fakeRestriction(id: "osm-ban", source: .osm, start: 300, end: 600),
            fakeRestriction(id: "rule-ok", source: .rules, verified: true, start: 400, end: 600),
        ])
        rig.warnings.update(along: 200, speedKmh: 30)
        // Cả hai luôn được báo; gần hơn thì hiện trước.
        XCTAssertEqual(try XCTUnwrap(rig.warnings.banner).id, "rosm-ban")
        XCTAssertEqual(rig.voice.alerts.count, 2, "mỗi hạn chế trong tầm được đọc, không chỉ hạn chế gần nhất")
    }

    /// Cả hai cùng đọc to được khi người dùng bật "đọc to luật chưa xác minh", hạn chế quan trọng đọc trước.
    func testImportantRestrictionIsSpokenBeforeUnverifiedOne() {
        let rig = EngineRig()
        rig.settings.speakUnverified = true
        rig.warnings.merge([], [], [
            fakeRestriction(id: "rule-x", source: .rules, verified: false, start: 50, end: 600),
            fakeRestriction(id: "osm-ban", source: .osm, verified: false, start: 100, end: 600),
        ])

        rig.warnings.update(along: 300, speedKmh: 30)

        XCTAssertEqual(rig.voice.alerts.map { $0.important }, [true, false])
    }

    func testUnverifiedRuleAloneIsShownButSilentByDefault() throws {
        let rig = EngineRig()
        rig.warnings.merge([], [], [fakeRestriction(id: "rule-x", source: .rules, verified: false, start: 50, end: 600)])

        rig.warnings.update(along: 300, speedKmh: 30)

        XCTAssertEqual(try XCTUnwrap(rig.warnings.banner).severity, .warning)
        XCTAssertTrue(rig.voice.alerts.isEmpty)
        XCTAssertTrue(rig.voice.haptics.isEmpty)

        rig.settings.showUnverified = false
        rig.warnings.update(along: 310, speedKmh: 30)
        XCTAssertNil(rig.warnings.banner, "tắt 'hiện luật chưa xác minh' thì không hiện")
    }

    /// Banner chỉ có một ô và hai chip: hai camera gần cộng một lệnh cấm phía trước không được đẩy mất lệnh cấm
    /// đang ở trong đoạn. Nó vào ô chip cuối, thế chỗ chip lệnh cấm phía trước.
    func testInsideBanIsNotPushedOffTheScreenByTwoHazardsAndABanAhead() throws {
        let rig = EngineRig()
        rig.warnings.merge([cameraHazard(id: 1, along: 330), cameraHazard(id: 2, along: 350)], [], [
            fakeRestriction(id: "rule-x", source: .rules, verified: false, start: 50, end: 600),    // đang ở trong (d = 0)
            fakeRestriction(id: "osm-ban", source: .osm, start: 500, end: 900),                     // phía trước 200 m
        ])

        rig.warnings.update(along: 300, speedKmh: 30)

        XCTAssertEqual(try XCTUnwrap(rig.warnings.banner).id, "h1")
        XCTAssertEqual(rig.warnings.upcoming.map { $0.id }, ["h2", "rrule-x"])
        XCTAssertEqual(rig.warnings.upcoming.last?.isInsideRestriction, true)
    }

    /// Cấm đỗ đang ở trong đoạn thì không được ưu tiên giữ chỗ kiểu đó.
    func testInsideParkingBanIsNotForcedIntoTheChips() throws {
        let rig = EngineRig()
        rig.warnings.merge([cameraHazard(id: 1, along: 330), cameraHazard(id: 2, along: 350)], [], [
            fakeRestriction(id: "osm-park", kind: .noParking, source: .osm, start: 20, end: 600),
            fakeRestriction(id: "osm-ban", source: .osm, start: 500, end: 900),
        ])

        rig.warnings.update(along: 300, speedKmh: 30)

        XCTAssertEqual(try XCTUnwrap(rig.warnings.banner).id, "h1")
        XCTAssertEqual(rig.warnings.upcoming.map { $0.id }, ["h2", "rosm-ban"])
        XCTAssertFalse(rig.warnings.upcoming.contains { $0.isInsideRestriction })
    }

    /// Lệnh cấm đang ở trong đã nằm sẵn trong banner hoặc chip thì không bị đổi chỗ hay lặp lại.
    func testInsideBanAlreadyShownIsLeftAlone() throws {
        let rig = EngineRig()
        rig.warnings.merge([cameraHazard(id: 1, along: 330)], [], [
            fakeRestriction(id: "osm-ban", source: .osm, start: 100, end: 600),    // đang ở trong, được báo luôn
        ])

        rig.warnings.update(along: 300, speedKmh: 30)

        let all = [rig.warnings.banner].compactMap { $0 } + rig.warnings.upcoming
        XCTAssertEqual(all.map { $0.id }, ["h1", "rosm-ban"])
    }

    // MARK: M1: lần đầu gặp khi đã ở trong đoạn mà giọng bận

    func testFirstContactInsideSectionWithBusyVoiceBuzzesOnceThenKeepsTryingToSpeak() throws {
        try withVietnamese {
            let rig = EngineRig()
            rig.warnings.merge([], [], [fakeRestriction(id: "osm-ban", source: .osm, start: 100, end: 600)])
            rig.voice.busy = true

            rig.warnings.update(along: 300, speedKmh: 30)    // đã ở trong đoạn (d = 0), giọng bận
            XCTAssertEqual(rig.voice.haptics, [.warning], "rung một lần ngay")
            XCTAssertTrue(rig.voice.alerts.isEmpty)

            rig.warnings.update(along: 310, speedKmh: 30)
            rig.warnings.update(along: 320, speedKmh: 30)
            XCTAssertEqual(rig.voice.haptics, [.warning], "không rung lại mỗi giây")
            XCTAssertTrue(rig.voice.alerts.isEmpty)

            rig.voice.busy = false
            rig.warnings.update(along: 330, speedKmh: 30)    // giọng rảnh: phải đọc, không bỏ vĩnh viễn
            XCTAssertEqual(rig.voice.alerts.count, 1)
            let text = try XCTUnwrap(rig.voice.alerts.first?.text)
            XCTAssertTrue(text.hasPrefix("Đang trong đoạn"), text)
            XCTAssertFalse(text.contains("Phía trước"), text)
            XCTAssertFalse(text.contains("0 mét"), text)
            XCTAssertEqual(rig.voice.haptics, [.warning], "đã rung rồi thì không rung thêm khi đọc")

            rig.warnings.update(along: 340, speedKmh: 30)
            XCTAssertEqual(rig.voice.alerts.count, 1, "đọc rồi thì không đọc lại")
        }
    }

    func testApproachingSectionSpeaksAheadOfIt() throws {
        try withVietnamese {
            let rig = EngineRig()
            rig.warnings.merge([], [], [fakeRestriction(id: "osm-ban", source: .osm, start: 500, end: 900)])

            rig.warnings.update(along: 300, speedKmh: 30)    // còn 200 m

            let text = try XCTUnwrap(rig.voice.alerts.first?.text)
            XCTAssertTrue(text.hasPrefix("Phía trước"), text)
            XCTAssertEqual(rig.voice.haptics, [.warning])
        }
    }

    /// Giọng bận khi còn dưới 30 m: rung một lần để người lái biết, nhưng không đánh dấu là đã báo,
    /// nên giọng rảnh lúc nào là đọc lúc đó (còn ở phía trước thì "Phía trước", đã vào đoạn thì "Đang trong đoạn").
    func testApproachingSectionWithBusyVoiceBuzzesOnceWithin30mAndStillSpeaksWhenFree() throws {
        try withVietnamese {
            let rig = EngineRig()
            rig.warnings.merge([], [], [fakeRestriction(id: "osm-ban", source: .osm, start: 500, end: 900)])
            rig.voice.busy = true

            rig.warnings.update(along: 300, speedKmh: 30)
            XCTAssertTrue(rig.voice.haptics.isEmpty, "còn xa: chưa rung, còn thời gian thử đọc")
            rig.warnings.update(along: 480, speedKmh: 30)    // còn 20 m
            XCTAssertEqual(rig.voice.haptics, [.warning])
            rig.warnings.update(along: 495, speedKmh: 30)
            XCTAssertEqual(rig.voice.haptics, [.warning], "không rung lại mỗi giây")

            rig.voice.busy = false
            rig.warnings.update(along: 498, speedKmh: 30)    // còn 2 m, giọng rảnh: phải đọc, không bỏ vĩnh viễn
            XCTAssertEqual(rig.voice.alerts.count, 1)
            XCTAssertTrue(try XCTUnwrap(rig.voice.alerts.first?.text).hasPrefix("Phía trước"))
            XCTAssertEqual(rig.voice.haptics, [.warning], "đã rung rồi thì không rung thêm khi đọc")

            rig.warnings.update(along: 520, speedKmh: 30)    // vào đoạn
            XCTAssertEqual(rig.voice.alerts.count, 1, "đọc rồi thì không đọc lại")
        }
    }

    func testBusyVoiceUntilInsideTheSectionStillSpeaksOnceFree() throws {
        try withVietnamese {
            let rig = EngineRig()
            rig.warnings.merge([], [], [fakeRestriction(id: "osm-ban", source: .osm, start: 500, end: 900)])
            rig.voice.busy = true
            rig.warnings.update(along: 480, speedKmh: 30)
            rig.warnings.update(along: 520, speedKmh: 30)    // đã vào đoạn mà giọng vẫn bận

            rig.voice.busy = false
            rig.warnings.update(along: 540, speedKmh: 30)

            XCTAssertEqual(rig.voice.alerts.count, 1)
            XCTAssertTrue(try XCTUnwrap(rig.voice.alerts.first?.text).hasPrefix("Đang trong đoạn"))
            XCTAssertEqual(rig.voice.haptics, [.warning])
        }
    }

    // MARK: Ưu tiên giữa các hạn chế khác loại

    /// Mọi luật trong data/restrictions.json đều chưa xác minh: cấm đỗ OSM (luôn được báo) không được đè lên lệnh cấm xe đó.
    func testUnverifiedVehicleBanIsNotMaskedByAnOSMParkingBan() throws {
        let rig = EngineRig()
        rig.warnings.merge([], [], [
            fakeRestriction(id: "rule-x", source: .rules, verified: false, start: 50, end: 600),
            fakeRestriction(id: "osm-park", kind: .noParking, source: .osm, start: 20, end: 600),
        ])

        rig.warnings.update(along: 300, speedKmh: 30)

        let banner = try XCTUnwrap(rig.warnings.banner)
        XCTAssertEqual(banner.id, "rrule-x")
        XCTAssertEqual(banner.restrictionKind, .vehicleBan)
        XCTAssertEqual(rig.warnings.upcoming.map { $0.id }, ["rosm-park"], "cấm đỗ hiện thành chip phụ")
        XCTAssertTrue(rig.voice.alerts.isEmpty, "luật chưa xác minh im theo mặc định, cấm đỗ không bao giờ đọc to")
    }

    /// Đang ở trong lệnh cấm chưa xác minh, phía trước có lệnh cấm OSM: banner là lệnh OSM, lệnh đang ở trong thành chip.
    func testInsideUnverifiedBanAndAnOSMBanAheadShowBoth() throws {
        try withVietnamese {
            let rig = EngineRig()
            rig.warnings.merge([], [], [
                fakeRestriction(id: "rule-x", source: .rules, verified: false, start: 50, end: 600),
                fakeRestriction(id: "osm-ban", source: .osm, start: 500, end: 900),
            ])

            rig.warnings.update(along: 300, speedKmh: 30)    // rule-x: d = 0; osm-ban: còn 200 m

            XCTAssertEqual(try XCTUnwrap(rig.warnings.banner).id, "rosm-ban")
            XCTAssertEqual(rig.warnings.upcoming.map { $0.id }, ["rrule-x"], "lệnh đang ở trong đoạn vẫn hiện thành chip")
            XCTAssertEqual(rig.voice.alerts.count, 1)
            XCTAssertTrue(try XCTUnwrap(rig.voice.alerts.first?.text).hasPrefix("Phía trước"))
        }
    }

    /// Chip xen với camera: thứ tự giữa các hạn chế không bị đảo, camera gần hơn thì hiện trước.
    func testRestrictionOrderIsKeptWhenMixedWithAHazard() throws {
        let rig = EngineRig()
        rig.warnings.merge([cameraHazard(along: 380)], [], [
            fakeRestriction(id: "rule-x", source: .rules, verified: false, start: 50, end: 600),
            fakeRestriction(id: "osm-ban", source: .osm, start: 500, end: 900),
        ])

        rig.warnings.update(along: 300, speedKmh: 30)

        XCTAssertEqual(try XCTUnwrap(rig.warnings.banner).id, "h1", "camera còn 80 m gần hơn")
        XCTAssertEqual(rig.warnings.upcoming.map { $0.id }, ["rosm-ban", "rrule-x"])
    }

    func testRestrictionsOffMeansNoBanner() {
        let rig = EngineRig()
        rig.settings.restrictionsEnabled = false
        rig.warnings.merge([], [], [fakeRestriction(id: "osm-ban", source: .osm, start: 100, end: 600)])

        rig.warnings.update(along: 300, speedKmh: 30)

        XCTAssertNil(rig.warnings.banner)
        XCTAssertTrue(rig.voice.alerts.isEmpty)
    }
}
