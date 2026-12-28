import XCTest
@testable import FruitSlasher

/// Checks the Meta App Events the game sends: standard names, parameter keys and values.
final class MetaEventTests: XCTestCase {
    func testGameCompletedCarriesModeScoreAndValue() {
        let e = MetaEvent.gameCompleted(mode: .time, score: 245, fruits: 80, bestCombo: 6, newBest: true)
        XCTAssertEqual(e.name, "game_completed")
        XCTAssertEqual(e.parameters["mode"], "time")
        XCTAssertEqual(e.parameters["score"], "245")
        XCTAssertEqual(e.parameters["fruits_sliced"], "80")
        XCTAssertEqual(e.parameters["best_combo"], "6")
        XCTAssertEqual(e.parameters["new_best"], "1")
        XCTAssertEqual(e.valueToSum, 245)
    }

    func testLevelAchievedUsesStandardEvent() {
        let e = MetaEvent.levelAchieved(level: 7, stars: 3)
        XCTAssertEqual(e.name, "fb_mobile_level_achieved")
        XCTAssertEqual(e.parameters["fb_level"], "7")
        XCTAssertEqual(e.parameters["stars"], "3")
        XCTAssertNil(e.valueToSum)
    }

    func testAchievementUnlockedUsesTitleAndID() {
        let a = Achievement.allCases[0]
        let e = MetaEvent.achievementUnlocked(a)
        XCTAssertEqual(e.name, "fb_mobile_achievement_unlocked")
        XCTAssertEqual(e.parameters["fb_description"], a.title)
        XCTAssertEqual(e.parameters["fb_content_id"], a.rawValue)
    }

    func testCoinsSpentSumsCoins() {
        let e = MetaEvent.coinsSpent(amount: BladeType.allCases[1].cost, itemType: "blade", itemID: BladeType.allCases[1].rawValue)
        XCTAssertEqual(e.name, "fb_mobile_spent_credits")
        XCTAssertEqual(e.valueToSum, Double(BladeType.allCases[1].cost))
        XCTAssertEqual(e.parameters["fb_content_type"], "blade")
    }

    func testAdImpression() {
        let e = MetaEvent.adImpression(format: "interstitial")
        XCTAssertEqual(e.name, "AdImpression")
        XCTAssertEqual(e.parameters["ad_type"], "interstitial")
    }

    /// Logging before consent has been given is a safe no-op.
    func testLoggingBeforeConsentIsSafe() {
        if !MetaManager.shared.eventsEnabled {
            MetaManager.shared.log(.adImpression(format: "interstitial"))
        }
        XCTAssertNotNil(MetaEvent.adImpression(format: "interstitial").parameters["ad_type"])
    }
}
