import XCTest

/// Captures App Store screenshots. Runs only when SCREENSHOTS=1 is set (see screenshots.yml);
/// the app is launched with `-screenshots`, which seeds demo progress and enables the
/// slicing autopilot so gameplay shots show real action.
final class AppStoreScreenshots: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SCREENSHOTS"] == "1", "Screenshot run only")
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitesting", "-screenshots"]
        app.launch()
    }

    private func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testCaptureAppStoreScreenshots() throws {
        XCTAssertTrue(app.buttons["playButton"].waitForExistence(timeout: 30))
        sleep(1)
        snap("01_main_menu")

        app.buttons["modesButton"].tap()
        XCTAssertTrue(app.buttons["mode_classic"].waitForExistence(timeout: 5))
        sleep(1)
        snap("02_game_modes")

        app.buttons["mode_classic"].tap()
        XCTAssertTrue(app.buttons["pauseButton"].waitForExistence(timeout: 10))
        sleep(4)
        snap("03_classic_slicing")
        sleep(3)
        snap("04_classic_combo")
        if app.buttons["pauseButton"].waitForExistence(timeout: 2) {
            app.buttons["pauseButton"].tap()
            XCTAssertTrue(app.buttons["mainMenuButton"].waitForExistence(timeout: 5))
            app.buttons["mainMenuButton"].tap()
        } else {
            // The demo run can lose its lives early; leave via the results screen instead.
            XCTAssertTrue(app.buttons["resultsMenuButton"].waitForExistence(timeout: 10))
            app.buttons["resultsMenuButton"].tap()
        }

        XCTAssertTrue(app.buttons["menu_blades"].waitForExistence(timeout: 10))
        app.buttons["menu_blades"].tap()
        sleep(2)
        snap("05_blades")
        app.buttons["Back"].tap()

        XCTAssertTrue(app.buttons["menu_themes"].waitForExistence(timeout: 10))
        app.buttons["menu_themes"].tap()
        sleep(2)
        snap("06_themes")
        app.buttons["Back"].tap()

        XCTAssertTrue(app.buttons["modesButton"].waitForExistence(timeout: 10))
        app.buttons["modesButton"].tap()
        XCTAssertTrue(app.buttons["mode_time"].waitForExistence(timeout: 5))
        app.buttons["mode_time"].tap()
        sleep(6)
        snap("07_time_mode")
        if !app.buttons["playAgainButton"].waitForExistence(timeout: 40) {
            XCTFail("results screen missing; flow: \(app.staticTexts["flowLog"].label)")
        }
        sleep(2)
        snap("08_new_high_score")
    }
}
