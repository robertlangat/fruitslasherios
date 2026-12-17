import CoreGraphics
import Foundation

enum GameEvent: Equatable {
    case scoreChanged(Int)
    case livesChanged(Int)
    case lifeLost
    case extraLife
    case combo(count: Int, message: String, bonus: Int)
    case critical(points: Int)
    case powerUp(PowerUpType)
    case shieldBlocked
    case timeAdded(Int)
    case timePenalty(Int)
    case finalCountdown(Int)
    case frenzy
    case gameOver(reason: String)
}

/// The rules of one game, independent of rendering. GameScene feeds it events
/// (slices, misses, bombs) and asks it what to launch each frame.
final class GameEngine {
    let mode: GameMode
    let rules: ModeRules
    var area: PlayArea
    var rng: SeededRandom

    private(set) var score = ScoreManager()
    private(set) var powerUps = PowerUpManager()
    private(set) var lives: Int
    let maxLives: Int
    private(set) var timeRemaining: TimeInterval?
    private(set) var elapsed: TimeInterval = 0
    private(set) var isOver = false
    private(set) var overReason = ""
    private(set) var pipelineSliced = 0
    private(set) var pipelinePassed = false
    private(set) var pipelineStars = 0
    private var pending: [SpawnItem] = []
    private var lastCountdown = -1

    var onEvent: ((GameEvent) -> Void)?

    var pipelineLevel: PipelineLevel? { (rules as? PipelineMode)?.level }
    var pipelineTotal: Int { (rules as? PipelineMode)?.totalFruit ?? 0 }

    init(mode: GameMode, area: PlayArea, pipelineLevel: Int = 1, seed: UInt64 = UInt64.random(in: 1...UInt64.max)) {
        self.mode = mode
        self.area = area
        self.rng = SeededRandom(seed: seed)
        switch mode {
        case .classic: rules = ClassicMode()
        case .time: rules = TimeMode()
        case .pipeline: rules = PipelineMode(level: pipelineLevel)
        case .oneShot: rules = OneShotMode()
        }
        lives = rules.startLives
        maxLives = rules.startLives
        timeRemaining = rules.timeLimit
    }

    private func emit(_ e: GameEvent) { onEvent?(e) }

    /// Advances the game. `realDt` is wall-clock time; the frozen power-up slows game time only.
    /// Returns objects to launch now.
    func update(realDt: TimeInterval, inFlight: Int) -> [SpawnItem] {
        guard !isOver else { return [] }
        powerUps.tick(realDt)
        let dt = realDt * powerUps.timeScale
        elapsed += dt

        if let t = timeRemaining {
            let left = max(0, t - realDt)
            timeRemaining = left
            let whole = Int(ceil(left))
            if left > 0 && whole <= TimeMode.warningSeconds && whole != lastCountdown {
                lastCountdown = whole
                emit(.finalCountdown(whole))
            }
            if left <= 0 {
                end("Time's up!")
                return []
            }
        }

        var out = pending
        pending.removeAll()
        out += rules.spawns(elapsed: elapsed, dt: dt, inFlight: inFlight, area: area, rng: &rng)

        if mode == .pipeline, rules.isScheduleFinished, inFlight == 0, out.isEmpty {
            finishPipeline()
        }
        return out
    }

    // MARK: events from the scene

    /// A fruit was cut. Returns the points awarded for the cut itself.
    @discardableResult
    func fruitSliced(critical: Bool = false) -> Int {
        guard !isOver else { return 0 }
        var points = score.sliceFruit(multiplier: powerUps.multiplier)
        if mode == .pipeline { pipelineSliced += 1 }
        if critical {
            let c = score.critical(multiplier: powerUps.multiplier)
            points += c
            emit(.critical(points: c))
        }
        emit(.scoreChanged(score.score))
        return points
    }

    /// A power-up item was cut.
    @discardableResult
    func powerUpSliced(_ p: PowerUpType) -> Int {
        guard !isOver else { return 0 }
        var points = 0
        switch p {
        case .golden:
            points = score.sliceGolden(multiplier: powerUps.multiplier)
        case .extraLife:
            if maxLives > 0 && lives < maxLives {
                lives += 1
                emit(.livesChanged(lives))
                emit(.extraLife)
            } else {
                score.add(10)
                points = 10
            }
        case .timeBonus:
            if let t = timeRemaining {
                timeRemaining = t + TimeMode.timeFruitBonus
                lastCountdown = -1
                emit(.timeAdded(Int(TimeMode.timeFruitBonus)))
            }
        case .frenzy:
            pending += WaveRules.frenzy(area: area, rng: &rng)
            emit(.frenzy)
        case .frozen, .double, .shield:
            powerUps.activate(p)
        }
        emit(.powerUp(p))
        emit(.scoreChanged(score.score))
        return points
    }

    /// Ends a swipe: adds the combo bonus. Returns the bonus.
    @discardableResult
    func swipeEnded(fruitCount: Int) -> Int {
        guard !isOver, fruitCount > 0 else { return 0 }
        let bonus = score.finishSwipe(count: fruitCount, multiplier: powerUps.multiplier)
        if let msg = ScoreManager.comboMessage(for: fruitCount) {
            emit(.combo(count: fruitCount, message: msg, bonus: bonus))
        }
        if bonus > 0 { emit(.scoreChanged(score.score)) }
        return bonus
    }

    func fruitMissed() {
        guard !isOver else { return }
        switch mode {
        case .classic:
            loseLife(reason: "Out of lives")
        case .oneShot:
            loseLife(reason: "A fruit got away")
        case .time, .pipeline:
            break
        }
    }

    /// Returns true if a shield absorbed the bomb.
    @discardableResult
    func bombHit() -> Bool {
        guard !isOver else { return true }
        if powerUps.consumeShield() {
            emit(.shieldBlocked)
            return true
        }
        switch mode {
        case .classic, .oneShot:
            end("You sliced a bomb!")
        case .time:
            let left = max(0, (timeRemaining ?? 0) - TimeMode.bombPenalty)
            timeRemaining = left
            emit(.timePenalty(Int(TimeMode.bombPenalty)))
            if left <= 0 { end("A bomb burned your last seconds") }
        case .pipeline:
            end("Bomb! Level failed")
        }
        return false
    }

    private func loseLife(reason: String) {
        lives = max(0, lives - 1)
        emit(.lifeLost)
        emit(.livesChanged(lives))
        if lives <= 0 { end(reason) }
    }

    private func finishPipeline() {
        guard let level = pipelineLevel else { return }
        pipelineStars = level.stars(sliced: pipelineSliced, total: pipelineTotal)
        pipelinePassed = pipelineStars > 0
        end(pipelinePassed ? "Level \(level.number) cleared!" : "Slice \(Int(level.passRatio * 100))% of the fruit to pass")
    }

    func end(_ reason: String) {
        guard !isOver else { return }
        isOver = true
        overReason = reason
        emit(.gameOver(reason: reason))
    }
}
