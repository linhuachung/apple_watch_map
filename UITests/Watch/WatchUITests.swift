import XCTest

@MainActor
final class WatchUITests: XCTestCase {
    private func labelled(_ text: String, _ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func testHomeAndSettingsOpen() {
        let app = launchApp()
        let settings = app.buttons["Cài đặt"].firstMatch
        require(settings, in: app, "nút Cài đặt")
        shot("1-man-dau")
        settings.tap()
        // Chỉ kiểm tiêu đề: vuốt tìm một mục cụ thể trên màn nhỏ dễ lướt quá mất.
        require(app.staticTexts["Cài đặt"].firstMatch, in: app, "màn Cài đặt")
        shot("2-cai-dat")
    }

    func testSimulatedDrive() {
        drive(arguments: [], prefix: "ban-do")
    }

    /// Chế độ chỉ mũi tên: bố cục này chật nhất trên đồng hồ.
    func testSimulatedDriveArrowOnly() {
        drive(arguments: ["-arrowOnly", "YES"], prefix: "mui-ten")
    }

    private func drive(arguments: [String], prefix: String) {
        let app = launchApp(UITestData.seededRecent + arguments)
        // Trên đồng hồ cả hàng là một nút mang tên địa điểm, không có phần tử chữ riêng.
        let recent = app.buttons[UITestData.name].firstMatch
        scrollTo(recent, in: app)
        require(recent, in: app, "địa điểm gần đây")
        recent.tap()
        startNavigation(app)

        let end = app.buttons["Kết thúc dẫn đường"]
        require(end, in: app, "màn dẫn đường")
        shot("\(prefix)-1-dan-duong")
        require(labelled("Tốc độ 55", app), in: app, "tốc độ 55 km/h")
        sleep(20)
        shot("\(prefix)-2-sau-20-giay")

        end.tap()
        let confirm = app.buttons["Kết thúc"]
        require(confirm, in: app, "hộp xác nhận kết thúc")
        confirm.tap()
        require(app.buttons["Cài đặt"].firstMatch, in: app, "quay về màn đầu")
    }
}
