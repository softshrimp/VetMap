import XCTest

final class VetMapScreenshotUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testOnboardingPagingKeepsActionsAvailable() {
        verifyOnboarding(accessibilityMode: false)
    }

    func testOnboardingLargestTextAndReducedMotion() {
        verifyOnboarding(accessibilityMode: true)
    }

    private func verifyOnboarding(accessibilityMode: Bool) {
        let app = XCUIApplication()
        app.launchArguments = [
            "-UITestShowOnboarding", "-UITestSuppressPrompts",
            "-AppleLanguages", "(zh-Hant)", "-AppleLocale", "zh_HK",
        ]
        if accessibilityMode {
            app.launchArguments += ["-UITestReduceMotion", "-UITestAccessibilityText"]
        }
        app.launch()
        let start = app.buttons["onboarding-start"]
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        for index in [2, 0, 1, 2] {
            let page = app.buttons["onboarding-page-\(index)"]
            XCTAssertTrue(page.isHittable)
            page.tap()
            XCTAssertTrue(start.isHittable, "Paging must not hide the primary action")
        }
        capture(accessibilityMode ? "Motion-Onboarding-AX5-Reduced" : "Motion-Onboarding")
        start.tap()
        XCTAssertTrue(start.waitForNonExistence(timeout: 5))
        app.terminate()
    }

    func testServiceSearchAndBrowseModeRecovery() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-hasSeenOnboarding", "YES", "-UITestSuppressPrompts",
            "-screenshotScreen", "04-Products",
            "-AppleLanguages", "(zh-Hant)", "-AppleLocale", "zh_HK",
        ]
        app.launch()
        let mode = app.buttons["service-browse-mode"]
        XCTAssertTrue(mode.waitForExistence(timeout: 30), "Live service catalog must load")
        for _ in 0..<3 {
            let previousLabel = mode.label
            mode.tap()
            XCTAssertNotEqual(mode.label, previousLabel)
        }
        let search = app.searchFields.firstMatch
        if !search.isHittable { app.swipeDown() }
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("vetmap-no-matching-service-98371")
        let empty = app.descendants(matching: .any)
            .matching(identifier: "service-search-empty").firstMatch
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        capture("Motion-Service-Empty")
        let clear = search.buttons.firstMatch
        XCTAssertTrue(clear.isHittable)
        clear.tap()
        XCTAssertTrue(empty.waitForNonExistence(timeout: 5))
        XCTAssertTrue(mode.exists)
        capture("Motion-Service-Recovered")
        app.terminate()
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testCaptureReleaseScreenshots() {
        let app = XCUIApplication()
        let screens = [
            "01-Map",
            "02-Clinics",
            "03-ClinicDetail",
            "04-Products",
            "05-Messages",
            "06-Profile",
        ]

        for screen in screens {
            app.terminate()
            app.launchArguments = [
                "-hasSeenOnboarding", "YES",
                "-UITestSuppressPrompts",
                "-screenshotScreen", screen == "06-Profile" ? "05-Profile" : screen,
            ]
            app.launch()

            XCTAssertTrue(
                app.wait(for: .runningForeground, timeout: 10),
                "\(screen) did not reach the foreground"
            )
            sleep(screen == "01-Map" ? 8 : 5)

            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = screen
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}
