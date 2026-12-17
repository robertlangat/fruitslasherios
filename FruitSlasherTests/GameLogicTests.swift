import CoreGraphics
import XCTest
@testable import FruitSlasher

final class ScoringTests: XCTestCase {
    func testSwipeTotalsMatchTable() {
        XCTAssertEqual(ScoreManager.swipeTotal(for: 1), 1)
        XCTAssertEqual(ScoreManager.swipeTotal(for: 2), 3)
        XCTAssertEqual(ScoreManager.swipeTotal(for: 3), 6)
        XCTAssertEqual(ScoreManager.swipeTotal(for: 4), 10)
        XCTAssertEqual(ScoreManager.swipeTotal(for: 5), 15)
        XCTAssertEqual(ScoreManager.swipeTotal(for: 6), 25)
        XCTAssertGreaterThan(ScoreManager.swipeTotal(for: 8), 25)
    }

    func testEachFruitScoresOnceAndComboBonusCompletesTheTable() {
        var s = ScoreManager()
        for _ in 0..<4 { s.sliceFruit() }
        XCTAssertEqual(s.score, 4)
        XCTAssertEqual(s.finishSwipe(count: 4), 6)
        XCTAssertEqual(s.score, 10, "4 fruit in one swipe are worth 10 in total")
        XCTAssertEqual(s.fruitsSliced, 4)
        XCTAssertEqual(s.bestCombo, 4)
    }

    func testComboMessages() {
        XCTAssertNil(ScoreManager.comboMessage(for: 2))
        XCTAssertEqual(ScoreManager.comboMessage(for: 3), "AMAZING!")
        XCTAssertEqual(ScoreManager.comboMessage(for: 6), "SUPER COMBO!")
        XCTAssertEqual(ScoreManager.comboMessage(for: 12), "FRUIT MASTER!")
    }

    func testGoldenAndCriticalPoints() {
        var s = ScoreManager()
        XCTAssertEqual(s.sliceGolden(), 50)
        XCTAssertEqual(s.critical(), 10)
        XCTAssertEqual(s.score, 60)
    }

    func testDoublePointsMultipliesEverything() {
        var s = ScoreManager()
        XCTAssertEqual(s.sliceFruit(multiplier: 2), 2)
        XCTAssertEqual(s.sliceFruit(multiplier: 2), 2)
        XCTAssertEqual(s.finishSwipe(count: 2, multiplier: 2), 2)
        XCTAssertEqual(s.score, 6)
    }
}

final class PhysicsTests: XCTestCase {
    func testFastSwipeAcrossFruitHitsEvenWithFarEndpoints() {
        XCTAssertTrue(PhysicsManager.bladeHits(CGPoint(x: -500, y: 0), CGPoint(x: 500, y: 10),
                                               objectFrom: .zero, to: .zero, radius: 30))
    }

    func testSwipeBesideFruitMisses() {
        XCTAssertFalse(PhysicsManager.bladeHits(CGPoint(x: -500, y: 100), CGPoint(x: 500, y: 100),
                                                objectFrom: .zero, to: .zero, radius: 30))
    }

    func testFruitCrossingBladeWithinAFrameIsHit() {
        XCTAssertTrue(PhysicsManager.bladeHits(CGPoint(x: 0, y: -50), CGPoint(x: 0, y: 50),
                                               objectFrom: CGPoint(x: -80, y: 0), to: CGPoint(x: 80, y: 0), radius: 5))
    }

    func testLaunchPeaksAtApex() {
        let start = CGPoint(x: 50, y: -100), apex = CGPoint(x: 200, y: 600)
        let g: CGFloat = 1000
        let v = PhysicsManager.launchVelocity(from: start, apex: apex, gravity: g)
        let t = PhysicsManager.timeToApex(height: apex.y - start.y, gravity: g)
        let p = PhysicsManager.position(start: start, velocity: v, gravity: g, time: t)
        XCTAssertEqual(p.x, apex.x, accuracy: 0.01)
        XCTAssertEqual(p.y, apex.y, accuracy: 0.01)
    }
}

final class ModeRuleTests: XCTestCase {
    let area = PlayArea(width: 390, height: 844)

    func testClassicLosesLifePerMissAndEndsAtZero() {
        let e = GameEngine(mode: .classic, area: area, seed: 1)
        XCTAssertEqual(e.lives, 3)
        e.fruitMissed(); e.fruitMissed()
        XCTAssertEqual(e.lives, 1)
        XCTAssertFalse(e.isOver)
        e.fruitMissed()
        XCTAssertTrue(e.isOver)
    }

    func testClassicBombEndsGameUnlessShielded() {
        let e = GameEngine(mode: .classic, area: area, seed: 1)
        e.powerUpSliced(.shield)
        XCTAssertTrue(e.bombHit(), "shield absorbs one bomb")
        XCTAssertFalse(e.isOver)
        XCTAssertFalse(e.bombHit())
        XCTAssertTrue(e.isOver)
    }

    func testExtraLifeRestoresOneLifeUpToMax() {
        let e = GameEngine(mode: .classic, area: area, seed: 1)
        e.fruitMissed()
        XCTAssertEqual(e.lives, 2)
        e.powerUpSliced(.extraLife)
        XCTAssertEqual(e.lives, 3)
        e.powerUpSliced(.extraLife)
        XCTAssertEqual(e.lives, 3, "never above the maximum")
    }

    func testTimeModeRunsSixtySecondsMissesFreeBombCostsFive() {
        let e = GameEngine(mode: .time, area: area, seed: 2)
        e.fruitMissed()
        XCTAssertFalse(e.isOver)
        e.bombHit()
        XCTAssertEqual(e.timeRemaining!, 55, accuracy: 0.001)
        e.powerUpSliced(.timeBonus)
        XCTAssertEqual(e.timeRemaining!, 65, accuracy: 0.001)
        for _ in 0..<64 { _ = e.update(realDt: 1, inFlight: 0) }
        XCTAssertFalse(e.isOver)
        _ = e.update(realDt: 1.5, inFlight: 0)
        XCTAssertTrue(e.isOver)
    }

    func testOneShotEndsOnFirstMiss() {
        let e = GameEngine(mode: .oneShot, area: area, seed: 3)
        XCTAssertEqual(e.lives, 1)
        e.fruitMissed()
        XCTAssertTrue(e.isOver)
    }

    func testOneShotEndsOnBomb() {
        let e = GameEngine(mode: .oneShot, area: area, seed: 3)
        e.bombHit()
        XCTAssertTrue(e.isOver)
    }

    func testWavesSpawnAndGetDenser() {
        let e = GameEngine(mode: .classic, area: area, seed: 4)
        var early = 0, late = 0
        for i in 0..<3000 {   // 150 s of play
            let n = e.update(realDt: 0.05, inFlight: 3).count
            if i < 600 { early += n } else if i >= 2400 { late += n }
        }
        XCTAssertGreaterThan(early, 0)
        XCTAssertGreaterThanOrEqual(late, early)
    }

    func testPipelineLevelClearsWhenEnoughFruitSliced() {
        let e = GameEngine(mode: .pipeline, area: area, pipelineLevel: 1, seed: 5)
        var launched: [SpawnItem] = []
        for _ in 0..<2000 where !e.isOver {
            let items = e.update(realDt: 0.05, inFlight: 0)
            for item in items {
                launched.append(item)
                if case .fruit = item.kind { e.fruitSliced() }
            }
        }
        XCTAssertTrue(e.isOver)
        XCTAssertTrue(e.pipelinePassed)
        XCTAssertEqual(e.pipelineStars, 3)
        XCTAssertGreaterThan(launched.count, 5)
    }

    func testPipelineFailsWhenTooManyMissed() {
        let e = GameEngine(mode: .pipeline, area: area, pipelineLevel: 2, seed: 6)
        for _ in 0..<2000 where !e.isOver { _ = e.update(realDt: 0.05, inFlight: 0) }
        XCTAssertTrue(e.isOver)
        XCTAssertFalse(e.pipelinePassed)
    }

    func testPipelineBombFailsLevel() {
        let e = GameEngine(mode: .pipeline, area: area, pipelineLevel: 5, seed: 7)
        e.bombHit()
        XCTAssertTrue(e.isOver)
        XCTAssertFalse(e.pipelinePassed)
    }

    func testCombosEmitMessage() {
        let e = GameEngine(mode: .classic, area: area, seed: 8)
        var events: [GameEvent] = []
        e.onEvent = { events.append($0) }
        for _ in 0..<5 { e.fruitSliced() }
        let bonus = e.swipeEnded(fruitCount: 5)
        XCTAssertEqual(bonus, 10)
        XCTAssertEqual(e.score.score, 15)
        XCTAssertTrue(events.contains(.combo(count: 5, message: "INCREDIBLE!", bonus: 10)))
    }
}

final class PowerUpTests: XCTestCase {
    func testFrozenAndDoubleExpire() {
        var p = PowerUpManager()
        p.activate(.frozen)
        p.activate(.double)
        XCTAssertTrue(p.isFrozen)
        XCTAssertEqual(p.multiplier, 2)
        XCTAssertLessThan(p.timeScale, 1)
        p.tick(5.1)
        XCTAssertFalse(p.isFrozen)
        XCTAssertTrue(p.isDouble)
        p.tick(5)
        XCTAssertFalse(p.isDouble)
        XCTAssertEqual(p.multiplier, 1)
    }

    func testShieldsStackUpToThree() {
        var p = PowerUpManager()
        for _ in 0..<5 { p.activate(.shield) }
        XCTAssertEqual(p.shields, 3)
        XCTAssertTrue(p.consumeShield())
        XCTAssertEqual(p.shields, 2)
    }

    func testFrenzyQueuesExtraFruit() {
        let e = GameEngine(mode: .classic, area: PlayArea(width: 390, height: 844), seed: 9)
        e.powerUpSliced(.frenzy)
        let items = e.update(realDt: 0.01, inFlight: 5)
        XCTAssertGreaterThanOrEqual(items.filter { if case .fruit = $0.kind { return true }; return false }.count, 8)
    }

    func testGoldenAddsFiftyPoints() {
        let e = GameEngine(mode: .time, area: PlayArea(width: 390, height: 844), seed: 10)
        XCTAssertEqual(e.powerUpSliced(.golden), 50)
        XCTAssertEqual(e.score.score, 50)
    }
}

final class AdFrequencyTests: XCTestCase {
    func testNoAdBeforeThreeGames() {
        var p = InterstitialPolicy()
        p.gameCompleted(); p.gameCompleted()
        XCTAssertFalse(p.shouldShow(now: 1000, launchTime: 0))
        p.gameCompleted()
        XCTAssertTrue(p.shouldShow(now: 1000, launchTime: 0))
    }

    func testNoAdSoonAfterLaunch() {
        var p = InterstitialPolicy()
        for _ in 0..<5 { p.gameCompleted() }
        XCTAssertFalse(p.shouldShow(now: 60, launchTime: 0))
        XCTAssertTrue(p.shouldShow(now: 121, launchTime: 0))
    }

    func testMinimumIntervalAndReset() {
        var p = InterstitialPolicy()
        for _ in 0..<3 { p.gameCompleted() }
        p.didShow(now: 500)
        for _ in 0..<3 { p.gameCompleted() }
        XCTAssertFalse(p.shouldShow(now: 600, launchTime: 0), "less than 120 s since the last ad")
        XCTAssertTrue(p.shouldShow(now: 621, launchTime: 0))
    }

    func testNeverTwoAtOnce() {
        var p = InterstitialPolicy()
        for _ in 0..<3 { p.gameCompleted() }
        p.isShowing = true
        XCTAssertFalse(p.shouldShow(now: 1000, launchTime: 0))
    }

    func testDebugUsesGoogleTestUnits() {
        #if DEBUG
        XCTAssertTrue(AdConfiguration.bannerID.hasPrefix("ca-app-pub-3940256099942544/"))
        XCTAssertTrue(AdConfiguration.interstitialID.hasPrefix("ca-app-pub-3940256099942544/"))
        #endif
        XCTAssertEqual(AdConfiguration.appID, "ca-app-pub-8306955081407788~2879574386")
    }
}

final class ProgressTests: XCTestCase {
    func testHighScoresPerModeAndPersistence() {
        let defaults = UserDefaults(suiteName: "test.\(UUID().uuidString)")!
        let store = ProgressStore(defaults: defaults)
        var p = store.load()
        let r1 = p.record(mode: .classic, score: 120, fruits: 40, bestCombo: 4)
        XCTAssertTrue(r1.newBest)
        let r2 = p.record(mode: .classic, score: 80, fruits: 10, bestCombo: 2)
        XCTAssertFalse(r2.newBest)
        p.record(mode: .time, score: 50, fruits: 30, bestCombo: 3)
        store.save(p)
        let loaded = store.load()
        XCTAssertEqual(loaded.highScore(.classic), 120)
        XCTAssertEqual(loaded.highScore(.time), 50)
        XCTAssertEqual(loaded.highScore(.oneShot), 0)
        XCTAssertEqual(loaded.totalFruitsSliced, 80)
        XCTAssertEqual(loaded.gamesPlayed, 3)
        XCTAssertEqual(loaded.coins, 250)
    }

    func testBladesUnlockOnlyWithEnoughCoins() {
        var p = PlayerProgress()
        p.coins = 100
        XCTAssertFalse(p.buy(blade: .fire))
        p.coins = 200
        XCTAssertTrue(p.buy(blade: .fire))
        XCTAssertEqual(p.coins, 50)
        XCTAssertTrue(p.unlockedBlades.contains("fire"))
    }

    func testAchievementsUnlock() {
        var p = PlayerProgress()
        let got = p.record(mode: .classic, score: 600, fruits: 120, bestCombo: 5).achievements
        XCTAssertTrue(got.contains(.firstSlice))
        XCTAssertTrue(got.contains(.slice100))
        XCTAssertTrue(got.contains(.combo5))
        XCTAssertTrue(got.contains(.score500))
        XCTAssertFalse(got.contains(.score1000))
    }

    func testPipelineUnlocksNextLevel() {
        var p = PlayerProgress()
        p.completePipeline(level: 1, stars: 2)
        XCTAssertEqual(p.pipelineUnlocked, 2)
        XCTAssertEqual(p.stars(level: 1), 2)
        p.completePipeline(level: 1, stars: 1)
        XCTAssertEqual(p.stars(level: 1), 2, "keeps the best star count")
    }
}
