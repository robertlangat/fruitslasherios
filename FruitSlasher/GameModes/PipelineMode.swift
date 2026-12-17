import CoreGraphics
import Foundation

/// One Pipeline level: a fixed sequence of fruit formations.
struct PipelineLevel: Equatable {
    let number: Int

    static let perStage = 10
    var stage: Int { (number - 1) / Self.perStage + 1 }
    var stageName: String { PipelineLevels.stageNames[min(stage, PipelineLevels.stageNames.count) - 1] }

    /// Share of the level's fruit that must be sliced to pass.
    var passRatio: Double { stage == 1 ? 0.7 : stage == 2 ? 0.75 : 0.8 }
    var gravityFactor: CGFloat { 1.1 + CGFloat(number - 1) * 0.022 }
    var groupCount: Int { 4 + number / 3 }
    var gapBetweenGroups: Double { max(0.55, 1.5 - Double(number) * 0.03) }
    var bombsAllowed: Bool { number >= 3 }

    /// Stars: pass = 1, 90% = 2, everything = 3.
    func stars(sliced: Int, total: Int) -> Int {
        guard total > 0 else { return 3 }
        let r = Double(sliced) / Double(total)
        if r >= 1 { return 3 }
        if r >= 0.9 { return 2 }
        if r >= passRatio { return 1 }
        return 0
    }
}

enum PipelineLevels {
    static let count = 30
    static let stageNames = ["Orchard", "Market", "Storm"]
    static func level(_ n: Int) -> PipelineLevel { PipelineLevel(number: n.clamped(1, count)) }
}

/// Pipeline: fruit appears in increasingly fast formations (lanes, rows, V shapes, fountains,
/// zig-zags). Slice them before they fall. Hitting a bomb fails the level.
final class PipelineMode: ModeRules {
    let mode: GameMode = .pipeline
    let level: PipelineLevel
    var startLives: Int { 0 }
    var timeLimit: TimeInterval? { nil }

    private var schedule: [(time: TimeInterval, item: SpawnItem)] = []
    private var cursor = 0
    private(set) var totalFruit = 0
    private var built = false

    init(level: Int) { self.level = PipelineLevels.level(level) }

    var isScheduleFinished: Bool { built && cursor >= schedule.count }

    func spawns(elapsed: TimeInterval, dt: TimeInterval, inFlight: Int, area: PlayArea, rng: inout SeededRandom) -> [SpawnItem] {
        if !built { build(area: area, rng: &rng) }
        var out: [SpawnItem] = []
        while cursor < schedule.count && schedule[cursor].time <= elapsed {
            out.append(schedule[cursor].item)
            cursor += 1
        }
        return out
    }

    enum Formation: CaseIterable { case lanes, row, vee, fountain, zigzag }

    func build(area: PlayArea, rng: inout SeededRandom) {
        built = true
        schedule.removeAll()
        let g = area.baseGravity * level.gravityFactor
        var t: TimeInterval = 0.8
        let formations: [Formation] = level.number < 3 ? [.lanes, .row, .fountain] : Formation.allCases
        for gi in 0..<level.groupCount {
            let f: Formation = gi == 0 ? .lanes : rng.pick(formations)
            let size = min(7, 3 + level.number / 6 + rng.int(0, 1))
            let items = formation(f, size: size, area: area, gravity: g, rng: &rng)
            var last: TimeInterval = 0
            for (offset, item) in items {
                schedule.append((t + offset, item))
                last = max(last, offset)
                if case .fruit = item.kind { totalFruit += 1 }
            }
            t += last + level.gapBetweenGroups
            if rng.chance(0.12) {
                let p: PowerUpType = rng.pick(GameMode.pipeline.allowedPowerUps)
                schedule.append((t - level.gapBetweenGroups * 0.5, WaveRules.arc(.powerUp(p), area: area, gravity: g, delay: 0, rng: &rng)))
            }
        }
        schedule.sort { $0.time < $1.time }
    }

    private func launch(_ kind: SpawnKind, x: CGFloat, apex: CGPoint, area: PlayArea, gravity: CGFloat) -> SpawnItem {
        let start = CGPoint(x: x, y: area.launchY)
        return SpawnItem(kind: kind, start: start, velocity: PhysicsManager.launchVelocity(from: start, apex: apex, gravity: gravity), gravity: gravity)
    }

    private func fruitOrBomb(_ rng: inout SeededRandom, index: Int) -> SpawnKind {
        if level.bombsAllowed && index > 0 && rng.chance(0.08 + Double(level.number) * 0.004) { return .bomb }
        return .fruit(rng.pick(FruitType.allCases))
    }

    func formation(_ f: Formation, size: Int, area: PlayArea, gravity g: CGFloat, rng: inout SeededRandom) -> [(TimeInterval, SpawnItem)] {
        let w = area.width, h = area.height
        let interval = max(0.18, 0.5 - Double(level.number) * 0.01)
        var out: [(TimeInterval, SpawnItem)] = []
        switch f {
        case .lanes:
            let lanes: [CGFloat] = [0.22, 0.5, 0.78]
            let pattern = [0, 1, 2, 1]
            for i in 0..<size {
                let x = w * lanes[pattern[i % pattern.count]]
                out.append((Double(i) * interval, launch(fruitOrBomb(&rng, index: i), x: x, apex: CGPoint(x: x, y: h * 0.7), area: area, gravity: g)))
            }
        case .row:
            // Simultaneous horizontal line: perfect for a combo swipe.
            let y = h * rng.range(0.6, 0.75)
            for i in 0..<size {
                let x = w * (0.15 + 0.7 * CGFloat(i) / CGFloat(max(1, size - 1)))
                out.append((0, launch(.fruit(rng.pick(FruitType.allCases)), x: x + rng.range(-12, 12), apex: CGPoint(x: x, y: y), area: area, gravity: g)))
            }
        case .vee:
            for i in 0..<size {
                let k = CGFloat(i) / CGFloat(max(1, size - 1))
                let x = w * (0.15 + 0.7 * k)
                let y = h * (0.82 - 0.3 * (1 - abs(k - 0.5) * 2))
                let tApex = Double(PhysicsManager.timeToApex(height: y - area.launchY, gravity: g))
                let tTop = Double(PhysicsManager.timeToApex(height: h * 0.82 - area.launchY, gravity: g))
                out.append((tTop - tApex, launch(fruitOrBomb(&rng, index: i), x: x, apex: CGPoint(x: x, y: y), area: area, gravity: g)))
            }
        case .fountain:
            let fromLeft = rng.chance(0.5)
            for i in 0..<size {
                let sx = fromLeft ? w * 0.08 : w * 0.92
                let ax = fromLeft ? w * (0.3 + 0.08 * CGFloat(i)) : w * (0.7 - 0.08 * CGFloat(i))
                out.append((Double(i) * interval * 0.8, launch(fruitOrBomb(&rng, index: i), x: sx, apex: CGPoint(x: ax.clamped(w * 0.15, w * 0.85), y: h * 0.75), area: area, gravity: g)))
            }
        case .zigzag:
            for i in 0..<size {
                let left = i % 2 == 0
                let sx = left ? w * 0.15 : w * 0.85
                let ax = left ? w * 0.7 : w * 0.3
                out.append((Double(i) * interval, launch(fruitOrBomb(&rng, index: i), x: sx, apex: CGPoint(x: ax, y: h * rng.range(0.6, 0.8)), area: area, gravity: g)))
            }
        }
        return out
    }
}
