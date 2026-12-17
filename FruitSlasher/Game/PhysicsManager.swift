import CoreGraphics
import Foundation

/// Size of the play area in scene points (origin bottom-left, y up).
struct PlayArea: Equatable {
    var width: CGFloat
    var height: CGFloat

    var launchY: CGFloat { -height * 0.12 }
    var killY: CGFloat { -height * 0.2 }
    /// Base fruit radius, scaled to the screen.
    var fruitRadius: CGFloat { max(26, min(width, height) * 0.085) }
    /// Gravity that makes a full-height throw last about 2.4 s; modes multiply this.
    var baseGravity: CGFloat { height * 1.25 }
}

enum SpawnKind: Equatable {
    case fruit(FruitType)
    case bomb
    case powerUp(PowerUpType)
}

struct SpawnItem: Equatable {
    var kind: SpawnKind
    var start: CGPoint
    var velocity: CGVector
    var gravity: CGFloat
    var delay: TimeInterval = 0
}

/// Small deterministic random generator so tests and replays are repeatable.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func unit() -> CGFloat { CGFloat(Double(next() >> 11) / Double(1 << 53)) }
    mutating func range(_ lo: CGFloat, _ hi: CGFloat) -> CGFloat { lo + (hi - lo) * unit() }
    mutating func chance(_ p: Double) -> Bool { Double(unit()) < p }
    mutating func int(_ lo: Int, _ hi: Int) -> Int { lo + Int(unit() * CGFloat(hi - lo + 1)).clamped(0, hi - lo) }
    mutating func pick<T>(_ items: [T]) -> T { items[int(0, items.count - 1)] }
}

extension Comparable {
    func clamped(_ lo: Self, _ hi: Self) -> Self { min(max(self, lo), hi) }
}

/// Ballistic launch maths and swipe hit testing.
enum PhysicsManager {
    static func timeToApex(height: CGFloat, gravity: CGFloat) -> CGFloat {
        sqrt(2 * max(1, height) / max(1, gravity))
    }

    /// Velocity that makes a projectile from `start` peak exactly at `apex`.
    static func launchVelocity(from start: CGPoint, apex: CGPoint, gravity: CGFloat) -> CGVector {
        let t = timeToApex(height: apex.y - start.y, gravity: gravity)
        return CGVector(dx: (apex.x - start.x) / t, dy: gravity * t)
    }

    static func position(start: CGPoint, velocity: CGVector, gravity: CGFloat, time t: CGFloat) -> CGPoint {
        CGPoint(x: start.x + velocity.dx * t, y: start.y + velocity.dy * t - 0.5 * gravity * t * t)
    }

    static func pointSegmentDistance(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let abx = b.x - a.x, aby = b.y - a.y
        let len2 = abx * abx + aby * aby
        if len2 < 1e-9 { return hypot(p.x - a.x, p.y - a.y) }
        let t = (((p.x - a.x) * abx + (p.y - a.y) * aby) / len2).clamped(0, 1)
        return hypot(p.x - (a.x + abx * t), p.y - (a.y + aby * t))
    }

    static func segmentsIntersect(_ p1: CGPoint, _ p2: CGPoint, _ q1: CGPoint, _ q2: CGPoint) -> Bool {
        func cross(_ ax: CGFloat, _ ay: CGFloat, _ bx: CGFloat, _ by: CGFloat) -> CGFloat { ax * by - ay * bx }
        let rx = p2.x - p1.x, ry = p2.y - p1.y, sx = q2.x - q1.x, sy = q2.y - q1.y
        let denom = cross(rx, ry, sx, sy)
        if abs(denom) < 1e-9 { return false }
        let qpx = q1.x - p1.x, qpy = q1.y - p1.y
        let t = cross(qpx, qpy, sx, sy) / denom
        let u = cross(qpx, qpy, rx, ry) / denom
        return t >= 0 && t <= 1 && u >= 0 && u <= 1
    }

    static func segmentDistance(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> CGFloat {
        if segmentsIntersect(a, b, c, d) { return 0 }
        return min(pointSegmentDistance(a, c, d), pointSegmentDistance(b, c, d),
                   pointSegmentDistance(c, a, b), pointSegmentDistance(d, a, b))
    }

    /// True if the blade segment a→b passes within `radius` of an object that moved c→d this frame.
    /// Testing whole segments means fast swipes and fast fruit never skip a hit.
    static func bladeHits(_ a: CGPoint, _ b: CGPoint, objectFrom c: CGPoint, to d: CGPoint, radius: CGFloat) -> Bool {
        segmentDistance(a, b, c, d) <= radius
    }

    /// A "critical" cut passes close to the centre at high speed.
    static func isCritical(_ a: CGPoint, _ b: CGPoint, center: CGPoint, radius: CGFloat, speed: CGFloat) -> Bool {
        speed >= 2200 && pointSegmentDistance(center, a, b) <= radius * 0.22
    }
}
