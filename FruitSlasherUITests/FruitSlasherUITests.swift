import XCTest

final class FruitSlasherUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Launches the app, starts Classic, pauses, resumes, swipes, then returns to the menu
    /// (from the pause menu, or from Game Over if the run already ended).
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
        pause.tap()
        XCTAssertTrue(app.buttons["resumeButton"].waitForExistence(timeout: 5))
        app.buttons["resumeButton"].tap()

        let window = app.windows.firstMatch
        for i in 0..<3 {
            let y = 0.4 + 0.05 * Double(i)
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: y))
                .press(forDuration: 0.01, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: y - 0.1)))
        }

        if pause.waitForExistence(timeout: 2) {
            pause.tap()
            XCTAssertTrue(app.buttons["mainMenuButton"].waitForExistence(timeout: 5))
            app.buttons["mainMenuButton"].tap()
        } else {
            XCTAssertTrue(app.buttons["resultsMenuButton"].waitForExistence(timeout: 10), "game over screen expected")
            app.buttons["resultsMenuButton"].tap()
        }
        XCTAssertTrue(app.buttons["playButton"].waitForExistence(timeout: 10))
    }

    /// One Shot ends on the first missed fruit; the results screen must appear and lead back to the menu.
    func testGameOverShowsResults() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
        XCTAssertTrue(app.buttons["modesButton"].waitForExistence(timeout: 20))
        app.buttons["modesButton"].tap()
        XCTAssertTrue(app.buttons["mode_oneShot"].waitForExistence(timeout: 5))
        app.buttons["mode_oneShot"].tap()
        XCTAssertTrue(app.buttons["pauseButton"].waitForExistence(timeout: 10))
        if !app.buttons["playAgainButton"].waitForExistence(timeout: 45) {
            XCTFail("results screen expected after game over; flow: \(app.staticTexts["flowLog"].label)")
        }
        XCTAssertTrue(app.staticTexts["finalScore"].exists)
        app.buttons["resultsMenuButton"].tap()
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
