import Foundation

/// One Shot: a single life. Missing any fruit or slicing a bomb ends the run.
/// Difficulty climbs quickly.
final class OneShotMode: WaveRules {
    init() {
        super.init(mode: .oneShot, curve: DifficultyCurve(
            rampSeconds: 100, gravity: 1.0...1.7, waveInterval: 1.0...2.4,
            fruitsStart: 1...3, fruitsEnd: 3...6, bombChance: 0.12...0.35, maxBombs: 2, powerUpChance: 0.1))
    }

    override var startLives: Int { 1 }
}
