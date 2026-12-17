import CoreGraphics
import Foundation

/// What a mode decides: lives, timer, and when and what to launch.
protocol ModeRules: AnyObject {
    var mode: GameMode { get }
    /// Lives at the start (0 = the mode has no lives).
    var startLives: Int { get }
    var timeLimit: TimeInterval? { get }
    /// Pipeline only: no more launches are coming.
    var isScheduleFinished: Bool { get }
    /// Called every frame with game time (slowed while frozen).
    func spawns(elapsed: TimeInterval, dt: TimeInterval, inFlight: Int, area: PlayArea, rng: inout SeededRandom) -> [SpawnItem]
}

/// Linear difficulty ramp shared by the wave-based modes.
struct DifficultyCurve {
    var rampSeconds: TimeInterval
    var gravity: ClosedRange<CGFloat>          // × area.baseGravity
    var waveInterval: ClosedRange<Double>      // seconds, start → end (reversed when lower bound is end)
    var fruitsStart: ClosedRange<Int>
    var fruitsEnd: ClosedRange<Int>
    var bombChance: ClosedRange<Double>
    var maxBombs: Int
    var powerUpChance: Double

    func t(_ elapsed: TimeInterval) -> Double { rampSeconds <= 0 ? 1 : min(1, elapsed / rampSeconds) }
    func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

    func gravityFactor(_ e: TimeInterval) -> CGFloat { CGFloat(lerp(Double(gravity.lowerBound), Double(gravity.upperBound), t(e))) }
    /// Interval shrinks from upperBound to lowerBound.
    func interval(_ e: TimeInterval) -> Double { lerp(waveInterval.upperBound, waveInterval.lowerBound, t(e)) }
    func bombs(_ e: TimeInterval) -> Double { lerp(bombChance.lowerBound, bombChance.upperBound, t(e)) }

    func fruitCount(_ e: TimeInterval, rng: inout SeededRandom) -> Int {
        let tt = t(e)
        let lo = Int(lerp(Double(fruitsStart.lowerBound), Double(fruitsEnd.lowerBound), tt).rounded())
        let hi = Int(lerp(Double(fruitsStart.upperBound), Double(fruitsEnd.upperBound), tt).rounded())
        return max(1, rng.int(lo, max(lo, hi)))
    }
}

/// Random arcing waves (Classic, Time, One Shot).
class WaveRules: ModeRules {
    let mode: GameMode
    let curve: DifficultyCurve
    var startLives: Int { 0 }
    var timeLimit: TimeInterval? { nil }
    var isScheduleFinished: Bool { false }
    private var timer: Double = 0.4

    init(mode: GameMode, curve: DifficultyCurve) {
        self.mode = mode
        self.curve = curve
    }

    func spawns(elapsed: TimeInterval, dt: TimeInterval, inFlight: Int, area: PlayArea, rng: inout SeededRandom) -> [SpawnItem] {
        timer -= dt
        let interval = curve.interval(elapsed)
        let emptyEarly = inFlight == 0 && timer < interval * 0.5
        guard timer <= 0 || emptyEarly else { return [] }
        timer = interval
        return Self.randomWave(curve: curve, elapsed: elapsed, area: area, powerUps: mode.allowedPowerUps, rng: &rng)
    }

    static func arc(_ kind: SpawnKind, area: PlayArea, gravity: CGFloat, delay: TimeInterval, rng: inout SeededRandom) -> SpawnItem {
        let w = area.width, h = area.height
        let sx = rng.range(w * 0.1, w * 0.9)
        let apexY = rng.range(h * 0.55, h * 0.86)
        let ax = (w * 0.5 + (sx - w * 0.5) * 0.35 + rng.range(-0.22, 0.22) * w).clamped(w * 0.12, w * 0.88)
        let start = CGPoint(x: sx, y: area.launchY)
        return SpawnItem(kind: kind, start: start,
                         velocity: PhysicsManager.launchVelocity(from: start, apex: CGPoint(x: ax, y: apexY), gravity: gravity),
                         gravity: gravity, delay: delay)
    }

    static func randomWave(curve: DifficultyCurve, elapsed: TimeInterval, area: PlayArea, powerUps: [PowerUpType], rng: inout SeededRandom) -> [SpawnItem] {
        let g = area.baseGravity * curve.gravityFactor(elapsed)
        let fruits = curve.fruitCount(elapsed, rng: &rng)
        var bombs = 0
        for i in 0..<curve.maxBombs where rng.chance(curve.bombs(elapsed) * (i == 0 ? 1 : 0.35)) { bombs += 1 }
        bombs = min(bombs, fruits)
        var kinds: [SpawnKind] = (0..<fruits).map { _ in .fruit(rng.pick(FruitType.allCases)) }
        // Bombs never lead a staggered wave.
        for _ in 0..<bombs { kinds.insert(.bomb, at: rng.int(1, kinds.count)) }
        if !powerUps.isEmpty && rng.chance(curve.powerUpChance) {
            kinds.append(.powerUp(rng.pick(powerUps)))
        }
        let stagger = rng.chance(0.5)
        var delay: TimeInterval = 0
        var out: [SpawnItem] = []
        for k in kinds {
            out.append(arc(k, area: area, gravity: g, delay: delay, rng: &rng))
            if stagger { delay += Double(rng.range(0.12, 0.3)) }
        }
        return out
    }

    /// Frenzy: a quick fountain of fruit from both sides.
    static func frenzy(area: PlayArea, rng: inout SeededRandom) -> [SpawnItem] {
        let g = area.baseGravity * 1.2
        var out: [SpawnItem] = []
        let n = rng.int(8, 12)
        for i in 0..<n {
            let fromLeft = i % 2 == 0
            let sx = fromLeft ? area.width * rng.range(0.05, 0.25) : area.width * rng.range(0.75, 0.95)
            let ax = fromLeft ? area.width * rng.range(0.45, 0.8) : area.width * rng.range(0.2, 0.55)
            let start = CGPoint(x: sx, y: area.launchY)
            let apex = CGPoint(x: ax, y: area.height * rng.range(0.55, 0.85))
            out.append(SpawnItem(kind: .fruit(rng.pick(FruitType.allCases)), start: start,
                                 velocity: PhysicsManager.launchVelocity(from: start, apex: apex, gravity: g),
                                 gravity: g, delay: Double(i) * 0.11))
        }
        return out
    }
}
