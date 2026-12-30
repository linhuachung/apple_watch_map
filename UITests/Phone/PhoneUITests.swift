import XCTest

@MainActor
final class PhoneUITests: XCTestCase {
    /// Hộp thoại xin quyền vị trí (Simulator dùng tiếng Anh). CI đã cấp quyền sẵn; đây là phòng khi cấp không được.
    private func allowLocationIfAsked() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons["Allow While Using App"]
        if allow.waitForExistence(timeout: 3) { allow.tap() }
    }

    private func openTab(_ title: String, _ app: XCUIApplication) {
        let tab = app.tabBars.buttons[title]
        require(tab, in: app, "tab \(title)")
        tab.tap()
    }

    func testTabsOpen() {
        let app = launchApp()
        allowLocationIfAsked()
        openTab("Dẫn đường", app)
        require(app.navigationBars["VietNav"], in: app, "màn đầu")
        shot("1-man-dau")
        openTab("Cài đặt", app)
        require(app.navigationBars["Cài đặt"], in: app, "màn Cài đặt")
        shot("2-cai-dat")
        let deleteButton = app.buttons["Xóa lịch sử và nơi đã lưu"]
        scrollTo(deleteButton, in: app)
        require(deleteButton, in: app, "nút xóa dữ liệu")
        shot("3-cai-dat-cuoi")
        openTab("Hướng dẫn", app)
        require(app.navigationBars["Hướng dẫn"], in: app, "màn Hướng dẫn")
        shot("4-huong-dan")
    }

    /// Dán tọa độ, lưu làm Nhà, rồi xóa dữ liệu: nơi đã lưu phải biến mất, kể cả sau khi mở lại app.
    func testSavePlaceThenDeleteData() {
        let app = launchApp()
        allowLocationIfAsked()
        openTab("Dẫn đường", app)

        let field = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "Hoặc dán link, toạ độ")).firstMatch
        scrollTo(field, in: app)
        require(field, in: app, "ô dán link")
        field.tap()
        field.typeText("\(UITestData.lat),\(UITestData.lon)\n")

        let save = app.buttons["Lưu địa điểm"]
        require(save, in: app, "màn lộ trình")
        scrollTo(save, in: app, maxSwipes: 4)
        save.tap()
        let setHome = app.buttons["Đặt làm Nhà"]
        require(setHome, in: app, "mục Đặt làm Nhà")
        setHome.tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let nothingSaved = app.staticTexts["Chưa có. Lưu địa điểm ở màn lộ trình."]
        require(app.navigationBars["VietNav"], in: app, "màn đầu")
        shot("5-da-luu-nha")

        openTab("Cài đặt", app)
        let homeRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Xóa Nhà")).firstMatch
        scrollTo(homeRow, in: app)
        require(homeRow, in: app, "Nhà vừa lưu trong Cài đặt")
        let deleteButton = app.buttons["Xóa lịch sử và nơi đã lưu"]
        scrollTo(deleteButton, in: app)
        require(deleteButton, in: app, "nút xóa dữ liệu")
        deleteButton.tap()
        let confirm = app.buttons["Xóa"]
        require(confirm, in: app, "hộp xác nhận xóa")
        shot("6-xac-nhan-xoa")
        confirm.tap()

        openTab("Dẫn đường", app)
        require(nothingSaved, in: app, "danh sách nơi đã lưu trống sau khi xóa")

        app.terminate()
        app.launch()
        openTab("Dẫn đường", app)
        require(nothingSaved, in: app, "danh sách vẫn trống sau khi mở lại app")
        shot("7-sau-khi-xoa")
    }

    /// Đi hết luồng chính: chọn điểm, tính đường, dẫn đường với xe ảo, rồi kết thúc.
    func testSimulatedDrive() {
        let app = launchApp(UITestData.seededRecent)
        allowLocationIfAsked()
        openTab("Dẫn đường", app)

        let recent = app.staticTexts[UITestData.name].firstMatch
        scrollTo(recent, in: app)
        require(recent, in: app, "địa điểm gần đây")
        recent.tap()
        startNavigation(app)

        let end = app.buttons["Kết thúc dẫn đường"]
        require(end, in: app, "màn dẫn đường")
        shot("8-dan-duong")
        // Xe ảo chạy 55 km/h: thấy đúng số này nghĩa là vị trí đang đi dọc tuyến và engine đang nhận.
        require(app.staticTexts["55"], in: app, "tốc độ 55 km/h")
        sleep(20)
        shot("9-dan-duong-sau-20-giay")

        end.tap()
        let confirm = app.buttons["Kết thúc"]
        require(confirm, in: app, "hộp xác nhận kết thúc")
        confirm.tap()
        require(app.navigationBars["VietNav"], in: app, "quay về màn đầu")
    }
}
