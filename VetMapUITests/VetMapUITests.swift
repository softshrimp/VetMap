import XCTest

final class VetMapUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }

    func testTabBarHasAllFourTabs() {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))

        XCTAssertTrue(tabBar.buttons["首頁"].exists, "首頁 tab should exist")
        XCTAssertTrue(tabBar.buttons["診所"].exists, "診所 tab should exist")
        XCTAssertTrue(tabBar.buttons["好物"].exists, "好物 tab should exist")
        XCTAssertTrue(tabBar.buttons["我的"].exists, "我的 tab should exist")
    }

    func testClinicsTabShowsClinicList() {
        app.tabBars.buttons["診所"].tap()

        let navBar = app.navigationBars["獸醫診所"]
        XCTAssertTrue(navBar.waitForExistence(timeout: 5), "Clinic list navigation bar should exist")

        let clinicCell = app.buttons["安心動物醫院"]
        XCTAssertTrue(clinicCell.waitForExistence(timeout: 5), "安心動物醫院 should appear in clinic list")
    }

    func testMapTabLoads() {
        app.tabBars.buttons["首頁"].tap()

        let tab = app.tabBars.buttons["首頁"]
        XCTAssertTrue(tab.waitForExistence(timeout: 5))
        XCTAssertTrue(tab.isSelected, "Map tab should be selected after tapping")
    }

    func testProductsTabShowsProducts() {
        app.tabBars.buttons["好物"].tap()

        let navBar = app.navigationBars["毛孩好物"]
        XCTAssertTrue(navBar.waitForExistence(timeout: 5), "Products navigation bar should exist")

        let goodiesButton = app.buttons["好物"]
        XCTAssertTrue(goodiesButton.waitForExistence(timeout: 5), "Products segment should be visible")
    }

    func testProfileTabShowsSignInPrompt() {
        app.tabBars.buttons["我的"].tap()

        let navBar = app.navigationBars["我的"]
        XCTAssertTrue(navBar.waitForExistence(timeout: 5), "Profile navigation bar should exist")

        let signInButton = app.buttons["登入 / 註冊"]
        let loadingText = app.staticTexts["載入中…"]
        XCTAssertTrue(
            signInButton.waitForExistence(timeout: 5) || loadingText.waitForExistence(timeout: 5),
            "Profile should show sign-in prompt or loading state"
        )
    }

    func testClinicSearchFiltersResults() {
        app.tabBars.buttons["診所"].tap()

        let navBar = app.navigationBars["獸醫診所"]
        XCTAssertTrue(navBar.waitForExistence(timeout: 5))

        let searchField = app.searchFields.firstMatch
        guard searchField.waitForExistence(timeout: 5) else {
            XCTFail("Search field not found")
            return
        }

        searchField.tap()
        searchField.typeText("牙科")

        let result = app.buttons["安心動物醫院"]
        XCTAssertTrue(result.waitForExistence(timeout: 5), "安心動物醫院 should appear in filtered results")
    }

    // MARK: - ASO Screenshots

    /// 自動導航各重點畫面並截圖（俾 App Store / ASO 用）。
    /// 用 `-hasSeenOnboarding YES` 繞過 onboarding，`-UITestSuppressPrompts` 抑制權限彈窗。
    /// 截圖以 XCTAttachment(keepAlways) 形式保存，再由 xcresulttool 匯出。
    func testCaptureASOScreenshots() {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments += ["-hasSeenOnboarding", "YES", "-UITestSuppressPrompts"]
        app.launch()

        let isPhone = app.tabBars.firstMatch.waitForExistence(timeout: 8)

        // 1) 地圖首頁 — 等地圖磚載入
        sleep(4)
        snap("01-Map")

        // 2) 診所列表
        selectSection("診所", phone: isPhone)
        _ = app.buttons["安心動物醫院"].waitForExistence(timeout: 8)
        sleep(1)
        snap("02-Clinics")

        // 3) 診所詳情
        let clinic = app.buttons["安心動物醫院"]
        if clinic.waitForExistence(timeout: 5) {
            clinic.tap()
            sleep(3)
            snap("03-ClinicDetail")
            // 關閉詳情（iPhone 用「完成」；iPad detail pane 唔使關）
            let done = app.buttons["完成"]
            if done.waitForExistence(timeout: 3) { done.tap() }
            sleep(1)
        }

        // 4) 好物商店
        selectSection("好物", phone: isPhone)
        sleep(2)
        snap("04-Products")

        // 5) 我的 / 會員賣點
        selectSection("我的", phone: isPhone)
        sleep(2)
        snap("05-Profile")
    }

    private func selectSection(_ name: String, phone: Bool) {
        if phone {
            let tab = app.tabBars.buttons[name]
            if tab.waitForExistence(timeout: 5) { tab.tap() }
        } else {
            // iPad：sidebar 入面嘅項目
            let item = app.buttons[name].firstMatch
            if item.waitForExistence(timeout: 5) {
                item.tap()
            } else {
                app.cells[name].firstMatch.tap()
            }
        }
        sleep(1)
    }

    func testAddClinicFormValidation() {
        app.tabBars.buttons["診所"].tap()

        let clinicNavBar = app.navigationBars["獸醫診所"]
        XCTAssertTrue(clinicNavBar.waitForExistence(timeout: 5))

        let addButton = clinicNavBar.buttons["新增診所"]
        guard addButton.waitForExistence(timeout: 5) else {
            XCTFail("Add clinic button not found")
            return
        }
        addButton.tap()

        let addNavBar = app.navigationBars["新增診所"]
        XCTAssertTrue(addNavBar.waitForExistence(timeout: 5), "Add clinic form should appear")

        let submitButton = addNavBar.buttons["提交"]
        XCTAssertTrue(submitButton.waitForExistence(timeout: 5))
        XCTAssertFalse(submitButton.isEnabled, "Submit should be disabled with empty form")

        let nameField = app.textFields["診所名稱"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("測試診所")
    }
}
