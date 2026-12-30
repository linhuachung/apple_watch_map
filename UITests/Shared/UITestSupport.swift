import XCTest

/// Dữ liệu và thao tác dùng chung cho test giao diện của app iPhone và app đồng hồ.
enum UITestData {
    /// Điểm thử ở TP.HCM, cách điểm xuất phát giả lập (10.7769, 106.7009) khoảng 6 km, để xe ảo (55 km/h)
    /// không đến nơi trong lúc test còn đang chạy.
    static let name = "San bay Tan Son Nhat"
    static let lat = 10.8131
    static let lon = 106.6627

    /// Tiếng Việt và "Chạy thử" (xe ảo chạy dọc tuyến), để không phụ thuộc GPS của Simulator.
    static let baseArguments = ["-lang", "vi", "-simulate", "YES"]

    /// Nạp sẵn một địa điểm "Gần đây" qua tham số khởi chạy (UserDefaults đọc `<hex>` thành Data),
    /// để không phải gõ chữ trên Simulator.
    static var seededRecent: [String] {
        let json = "[{\"name\":\"\(name)\",\"subtitle\":\"\",\"lat\":\(lat),\"lon\":\(lon)}]"
        let hex = json.utf8.map { String(format: "%02x", $0) }.joined()
        return ["-recents.v1", "<\(hex)>"]
    }
}

@MainActor
extension XCTestCase {
    func launchApp(_ extra: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = UITestData.baseArguments + extra
        app.launch()
        return app
    }

    /// Chụp màn hình, giữ lại cả khi test đạt.
    func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Chữ và nút đang có trên màn hình, để đọc được lý do hỏng ngay trong log CI.
    func screenText(_ app: XCUIApplication) -> String {
        let elements = Array(app.staticTexts.allElementsBoundByIndex.prefix(20))
            + Array(app.buttons.allElementsBoundByIndex.prefix(20))
        let labels = elements.map(\.label).filter { !$0.isEmpty }
        return "Đang thấy: " + labels.joined(separator: " | ")
    }

    func require(_ element: XCUIElement, in app: XCUIApplication, _ what: String, timeout: TimeInterval = 20,
                 file: StaticString = #filePath, line: UInt = #line) {
        if !element.waitForExistence(timeout: timeout) {
            shot("loi-\(what)")
            XCTFail("Không thấy \(what). \(screenText(app))", file: file, line: line)
        }
    }

    /// Danh sách chỉ dựng phần đang thấy: vuốt lên cho tới khi phần tử bấm được.
    func scrollTo(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 12) {
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
    }

    /// Nút "Bắt đầu" chỉ bật khi đã tính xong đường (cần mạng tới máy chủ Apple Maps).
    func startNavigation(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let start = app.buttons["Bắt đầu"].firstMatch
        require(start, in: app, "nút Bắt đầu", file: file, line: line)
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: start)
        if XCTWaiter().wait(for: [enabled], timeout: 90) != .completed {
            shot("loi-tinh-duong")
            XCTFail("Không tính được đường sau 90 giây. \(screenText(app))", file: file, line: line)
        }
        shot("lo-trinh")
        start.tap()
    }
}
