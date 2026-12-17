import Foundation

/// Scoring rules. Every fruit scores once, the moment it is cut; the rest of the swipe's
/// combo value is added as a bonus when the finger lifts.
struct ScoreManager {
    static let goldenPoints = 50
    static let criticalPoints = 10

    private(set) var score = 0
    private(set) var fruitsSliced = 0
    private(set) var bestCombo = 0

    /// Total points for slicing `count` fruits in one swipe (before power-up multipliers).
    /// 1→1, 2→3, 3→6, 4→10, 5→15, 6→25, then +5 for every extra fruit.
    static func swipeTotal(for count: Int) -> Int {
        switch count {
        case ..<1: return 0
        case 1: return 1
        case 2: return 3
        case 3: return 6
        case 4: return 10
        case 5: return 15
        default: return 25 + (count - 6) * 5
        }
    }

    static func comboMessage(for count: Int) -> String? {
        switch count {
        case ..<3: return nil
        case 3: return "AMAZING!"
        case 4: return "PERFECT!"
        case 5: return "INCREDIBLE!"
        case 6: return "SUPER COMBO!"
        case 7: return "UNSTOPPABLE!"
        default: return "FRUIT MASTER!"
        }
    }

    /// A regular fruit: 1 point × multiplier. Returns the points awarded.
    mutating func sliceFruit(multiplier: Int = 1) -> Int {
        fruitsSliced += 1
        let p = 1 * multiplier
        score += p
        return p
    }

    /// The golden fruit counts as a fruit but is worth 50.
    mutating func sliceGolden(multiplier: Int = 1) -> Int {
        fruitsSliced += 1
        let p = Self.goldenPoints * multiplier
        score += p
        return p
    }

    mutating func critical(multiplier: Int = 1) -> Int {
        let p = Self.criticalPoints * multiplier
        score += p
        return p
    }

    /// Adds the combo bonus for a finished swipe and returns it.
    mutating func finishSwipe(count: Int, multiplier: Int = 1) -> Int {
        guard count > 0 else { return 0 }
        bestCombo = max(bestCombo, count)
        let bonus = (Self.swipeTotal(for: count) - count) * multiplier
        score += bonus
        return bonus
    }

    mutating func add(_ points: Int) { score = max(0, score + points) }
}
