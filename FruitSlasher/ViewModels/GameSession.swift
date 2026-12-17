import SpriteKit
import SwiftUI

/// Bridges the running SpriteKit scene to the SwiftUI HUD.
final class GameSession: ObservableObject, GameSceneDelegate {
    struct ActivePowerUp: Identifiable, Equatable {
        var type: PowerUpType
        var remaining: Double?
        var count: Int
        var id: String { type.rawValue }
    }

    let mode: GameMode
    let level: Int
    let best: Int
    let scene: GameScene

    @Published private(set) var score = 0
    @Published private(set) var lives = 0
    @Published private(set) var maxLives = 0
    @Published private(set) var timeLeft: Double?
    @Published private(set) var combo = 0
    @Published private(set) var powerUps: [ActivePowerUp] = []
    @Published private(set) var isPaused = false
    @Published private(set) var finalCountdown = false
    @Published private(set) var shields = 0

    var onFinished: ((GameSession) -> Void)?
    private var timer: Timer?
    private var finished = false

    init(mode: GameMode, level: Int, best: Int, blade: BladeType, theme: ThemeType, shake: Bool) {
        self.mode = mode
        self.level = level
        self.best = best
        let bounds = UIScreen.main.bounds.size
        scene = GameScene(size: bounds, mode: mode, pipelineLevel: level, blade: blade, theme: theme)
        scene.screenShake = shake
        scene.gameDelegate = self
        lives = scene.engine.lives
        maxLives = scene.engine.maxLives
        timeLeft = scene.engine.timeRemaining
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.refresh() }
    }

    deinit { timer?.invalidate() }

    var pipelineInfo: String? {
        guard let lvl = scene.engine.pipelineLevel else { return nil }
        return "LEVEL \(lvl.number) · \(scene.engine.pipelineSliced)/\(max(scene.engine.pipelineTotal, 1))"
    }

    func refresh() {
        let e = scene.engine!
        if score != e.score.score { score = e.score.score }
        if lives != e.lives { lives = e.lives }
        if let t = e.timeRemaining {
            let rounded = (t * 10).rounded() / 10
            if timeLeft != rounded { timeLeft = rounded }
            let warn = t <= Double(TimeMode.warningSeconds)
            if finalCountdown != warn { finalCountdown = warn }
        }
        let list = e.powerUps.active.map { item -> ActivePowerUp in
            let rem = item.remaining.map { r in (r * 10).rounded() / 10 }
            return ActivePowerUp(type: item.type, remaining: rem, count: item.count)
        }
        if list != powerUps { powerUps = list }
    }

    func pause() {
        guard !isPaused, !finished else { return }
        isPaused = true
        scene.cancelSwipes()
        scene.isPaused = true
        scene.view?.isPaused = true
        AudioManager.shared.setMusicDucked(true)
    }

    func resume() {
        guard isPaused else { return }
        isPaused = false
        scene.view?.isPaused = false
        scene.isPaused = false
        AudioManager.shared.setMusicDucked(false)
    }

    func stop() {
        finished = true
        timer?.invalidate()
        timer = nil
        scene.isPaused = true
    }

    // MARK: GameSceneDelegate

    func gameScene(_ scene: GameScene, didEmit event: GameEvent) {
        DispatchQueue.main.async { self.refresh() }
    }

    func gameSceneDidChangeCombo(_ scene: GameScene, count: Int) {
        DispatchQueue.main.async { if self.combo != count { self.combo = count } }
    }

    func gameSceneDidFinish(_ scene: GameScene) {
        DispatchQueue.main.async {
            guard !self.finished else { return }
            self.refresh()
            self.stop()
            self.onFinished?(self)
        }
    }
}
