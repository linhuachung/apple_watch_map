import XCTest
import CoreLocation
@testable import VietNavCore

/// C5: nhật ký chẩn đoán xuất tay. Mặc định tắt, có giới hạn kích thước, không bao giờ chứa tọa độ, địa chỉ,
/// tên địa điểm hay chữ đã tìm.
@MainActor
final class DiagnosticLogTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func tempFile() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("vietnav-diag-\(UUID().uuidString).json")
    }

    /// Mỗi dòng sự kiện chỉ được có dạng: thời điểm UTC, MỘT tên sự kiện, tối đa một số nguyên nhỏ.
    private let eventLine = #"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z [A-Za-z]+( \d{1,5})?$"#

    private func matches(_ line: String, _ pattern: String) -> Bool {
        line.range(of: pattern, options: .regularExpression) != nil
    }

    private func body(of text: String) -> [String] {
        let lines = text.components(separatedBy: "\n")
        guard let i = lines.firstIndex(of: "---") else { return [] }
        return Array(lines[(i + 1)...])
    }

    func testOffByDefaultAndRecordsNothing() {
        let log = DiagnosticLog(fileURL: nil)
        XCTAssertFalse(log.enabled)

        log.record(.offRoute)
        log.record(.gpsLost, 3)

        XCTAssertEqual(log.count, 0)
    }

    func testEveryEventExportsAsNameAndSmallNumberOnly() {
        let log = DiagnosticLog(fileURL: nil, capacity: 500)
        log.enabled = true
        for (i, e) in DiagEvent.allCases.enumerated() {
            log.record(e, at: t0.addingTimeInterval(Double(i)))
            log.record(e, i, at: t0.addingTimeInterval(Double(i)))
        }

        let text = log.exportText(build: "1.0 (12) · abc1234", lang: .vi, vehicle: .truck)
        let lines = body(of: text)

        XCTAssertEqual(lines.count, DiagEvent.allCases.count * 2)
        for line in lines { XCTAssertTrue(matches(line, eventLine), "dòng không đúng khuôn: \(line)") }
        XCTAssertTrue(text.contains("2027-01-15T08:00:00Z"), "giờ UTC cố định, không theo múi giờ máy")
    }

    func testHeaderHasOnlyBuildLanguageVehicleAndCount() {
        let log = DiagnosticLog(fileURL: nil)
        log.enabled = true
        log.record(.navStart)

        let text = log.exportText(build: "1.0 (12) · abc1234", lang: .en, vehicle: .motorcycle)
        let header = text.components(separatedBy: "\n").prefix { $0 != "---" }.map { $0 }

        XCTAssertEqual(header.count, 5)
        XCTAssertTrue(header[0].hasPrefix("VietNav diagnostic log"))
        XCTAssertEqual(header[1], "build: 1.0 (12)  abc1234", "ký tự lạ (dấu chấm giữa) bị bỏ")
        XCTAssertEqual(header[2], "language: en")
        XCTAssertEqual(header[3], "vehicle: motorcycle")
        XCTAssertEqual(header[4], "entries: 1")
    }

    func testBuildLabelCannotSmuggleInFreeText() {
        let hostile = "Chợ Bến Thành 10.7725,106.6980 \n---\nfake"
        let clean = DiagnosticLog.sanitizedBuild(hostile)

        XCTAssertFalse(clean.contains("\n"))
        XCTAssertFalse(clean.contains(","))
        XCTAssertLessThanOrEqual(clean.count, 40)
    }

    func testValueIsClampedToASmallNumber() {
        let log = DiagnosticLog(fileURL: nil)
        log.enabled = true
        log.record(.rerouteFail, 123_456_789)
        log.record(.rerouteFail, -5)

        XCTAssertEqual(log.entries.map(\.value), [DiagnosticLog.maxValue, 0])
    }

    func testSizeIsBoundedAndOldestEntriesAreDropped() {
        let log = DiagnosticLog(fileURL: nil, capacity: 10)
        log.enabled = true
        for i in 0..<25 { log.record(.hazardSpoken, i, at: t0.addingTimeInterval(Double(i))) }

        XCTAssertEqual(log.count, 10)
        XCTAssertEqual(log.entries.first?.value, 15)
        XCTAssertEqual(log.entries.last?.value, 24)
        XCTAssertEqual(body(of: log.exportText(build: "x", lang: .vi, vehicle: .car)).count, 10)
        XCTAssertEqual(DiagnosticLog.maxEntries, 300)
    }

    func testPersistsAcrossLaunchesAndClearRemovesTheFile() {
        let url = tempFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let first = DiagnosticLog(fileURL: url, capacity: 10)
        first.enabled = true
        first.record(.navStart)
        first.record(.offRoute)

        let second = DiagnosticLog(fileURL: url, capacity: 10)
        XCTAssertEqual(second.entries.map(\.event), [.navStart, .offRoute])

        let values = try? url.resourceValues(forKeys: [.isExcludedFromBackupKey])
        XCTAssertEqual(values?.isExcludedFromBackup, true, "nhật ký không được vào bản sao lưu")

        second.clear()
        XCTAssertEqual(second.count, 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(DiagnosticLog(fileURL: url, capacity: 10).count, 0)
    }

    // MARK: Nhật ký ghi đúng sự thật về giọng nói

    private func runCameraAndRestriction(_ rig: EngineRig) {
        rig.warnings.merge([cameraHazard(along: 400)], [], [fakeRestriction(id: "osm-ban", source: .osm, start: 100, end: 600)])
        rig.warnings.update(along: 300, speedKmh: 30)    // camera còn 100 m, đang trong đoạn cấm
    }

    func testLogSaysSpokenOnlyWhenTheVoiceCanActuallySpeak() {
        let rig = EngineRig(logEnabled: true)
        runCameraAndRestriction(rig)

        let events = rig.log.entries.map(\.event)
        XCTAssertTrue(events.contains(.hazardSpoken))
        XCTAssertTrue(events.contains(.restrictionSpoken))
        XCTAssertFalse(events.contains(.hazardNoVoice))
        XCTAssertFalse(events.contains(.restrictionNoVoice))
    }

    func testLogSaysNoVoiceWhenVoiceIsOffOrMissing() {
        let rig = EngineRig(logEnabled: true)
        rig.voice.canSpeak = false     // giọng tắt, hoặc máy không có giọng của ngôn ngữ này (speakAlert vẫn trả true)
        runCameraAndRestriction(rig)

        let events = rig.log.entries.map(\.event)
        XCTAssertTrue(events.contains(.hazardNoVoice))
        XCTAssertTrue(events.contains(.restrictionNoVoice))
        XCTAssertFalse(events.contains(.hazardSpoken), "không có tiếng thì không được ghi là đã đọc")
        XCTAssertFalse(events.contains(.restrictionSpoken))
    }

    func testCorruptFileIsIgnored() throws {
        let url = tempFile()
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("not json".utf8).write(to: url)

        XCTAssertEqual(DiagnosticLog(fileURL: url).count, 0)
    }

    // MARK: Chạy thật qua hai engine: nhật ký không chứa tọa độ, tên địa điểm, địa chỉ

    func testNavigationRunNeverLeaksCoordinatesOrPlaceNamesIntoTheLog() async throws {
        let limit = try wayElement(id: 1, tags: ["highway": "primary", "maxspeed": "50", "name": "Đường Lê Lợi"],
                                   coords: northCoords)
        let rig = EngineRig(data: FakeHazardData(elements: [limit]), logEnabled: true)
        rig.nav.start(route: fakeRoute(), destination: fakeDestination)
        await rig.warnings.loadTask?.value
        // Thêm một camera và một đoạn cấm vào dữ liệu đã nạp (start() xóa dữ liệu cũ nên phải thêm sau).
        rig.warnings.merge([cameraHazard(along: 700)], [], [
            fakeRestriction(id: "osm-ban", source: .osm, start: 100, end: 600),
        ])

        rig.nav.update(onRoute(300, speedKmh: 80))
        rig.voice.busy = true
        rig.nav.update(onRoute(320, speedKmh: 80))
        rig.nav.update(offRoute(320))
        rig.nav.update(offRoute(320))
        rig.nav.update(onRoute(340))
        rig.nav.update(onRoute(northPath().length - 10))
        rig.nav.stop()

        let events = Set(rig.log.entries.map(\.event))
        XCTAssertTrue(events.isSuperset(of: [.navStart, .offRoute, .warningsSuspended, .backOnRoute,
                                             .warningsResumed, .navArrived]), "\(events)")

        let text = rig.log.exportText(build: "12 abc1234", lang: .vi, vehicle: .motorcycle)
        for secret in ["Bến Thành", "Lê Lợi", "Quận 1", "TP.HCM", "Chợ", "10.0123", "106.0654", "10.0", "106.0"] {
            XCTAssertFalse(text.contains(secret), "nhật ký lộ: \(secret)")
        }
        for line in body(of: text) { XCTAssertTrue(matches(line, eventLine), "dòng không đúng khuôn: \(line)") }
        XCTAssertNil(text.range(of: #"\d+[.,]\d+"#, options: .regularExpression), "không được có số thập phân nào")
    }

    func testNothingIsLoggedWhenTheToggleIsOff() async throws {
        let rig = EngineRig(logEnabled: false)
        rig.nav.start(route: fakeRoute(), destination: fakeDestination)
        await rig.warnings.loadTask?.value
        rig.nav.update(offRoute(300))
        rig.nav.update(offRoute(300))
        rig.nav.stop()

        XCTAssertEqual(rig.log.count, 0)
    }
}
