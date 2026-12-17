import XCTest

final class FruitSlasherUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Launches the app, starts Classic, swipes, pauses and returns to the menu.
    func testLaunchPlayPauseAndReturn() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()

        let play = app.buttons["playButton"]
        XCTAssertTrue(play.waitForExistence(timeout: 15), "main menu should appear after the splash")
        dismissSystemAlerts(app)
        play.tap()

        let pause = app.buttons["pauseButton"]
        XCTAssertTrue(pause.waitForExistence(timeout: 10))
        let window = app.windows.firstMatch
        for i in 0..<6 {
            let y = 0.35 + 0.05 * Double(i % 3)
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: y))
                .press(forDuration: 0.01, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: y - 0.1)))
        }
        pause.tap()
        XCTAssertTrue(app.buttons["resumeButton"].waitForExistence(timeout: 5))
        app.buttons["mainMenuButton"].tap()
        XCTAssertTrue(app.buttons["playButton"].waitForExistence(timeout: 10))
    }

    func testModeSelectionShowsAllModes() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
        XCTAssertTrue(app.buttons["modesButton"].waitForExistence(timeout: 15))
        dismissSystemAlerts(app)
        app.buttons["modesButton"].tap()
        for id in ["mode_classic", "mode_time", "mode_pipeline", "mode_oneShot"] {
            XCTAssertTrue(app.buttons[id].waitForExistence(timeout: 5), "\(id) missing")
        }
    }

    /// Consent / tracking / Game Center prompts can appear on a fresh simulator.
    private func dismissSystemAlerts(_ app: XCUIApplication) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Ask App Not to Track", "Don’t Allow", "Not Now", "Cancel"] {
            let b = springboard.buttons[label]
            if b.waitForExistence(timeout: 1) { b.tap() }
        }
    }
}
