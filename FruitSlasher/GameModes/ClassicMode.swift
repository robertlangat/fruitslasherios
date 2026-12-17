import Foundation

/// Classic: three lives. A missed fruit costs a life; slicing a bomb ends the game
/// (unless a shield is active). Waves get faster and denser.
final class ClassicMode: WaveRules {
    static let lives = 3

    init() {
        super.init(mode: .classic, curve: DifficultyCurve(
            rampSeconds: 150, gravity: 1.0...1.6, waveInterval: 1.0...2.6,
            fruitsStart: 1...3, fruitsEnd: 3...7, bombChance: 0.1...0.35, maxBombs: 2, powerUpChance: 0.1))
    }

    override var startLives: Int { Self.lives }
}
