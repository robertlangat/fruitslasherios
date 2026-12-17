import Foundation

/// Time: 60 seconds to score as much as possible. Missed fruit costs nothing,
/// a bomb burns 5 seconds, and the Time Fruit adds 10.
final class TimeMode: WaveRules {
    static let duration: TimeInterval = 60
    static let bombPenalty: TimeInterval = 5
    static let timeFruitBonus: TimeInterval = 10
    static let warningSeconds = 10
    /// Shorter rounds for automated screenshot runs only.
    static var durationOverride: TimeInterval?

    init() {
        super.init(mode: .time, curve: DifficultyCurve(
            rampSeconds: 60, gravity: 1.05...1.5, waveInterval: 0.8...1.7,
            fruitsStart: 2...4, fruitsEnd: 4...7, bombChance: 0.15...0.35, maxBombs: 2, powerUpChance: 0.16))
    }

    override var timeLimit: TimeInterval? { Self.durationOverride ?? Self.duration }
}
