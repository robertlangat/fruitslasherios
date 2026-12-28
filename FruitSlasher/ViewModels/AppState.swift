import SwiftUI

/// App-wide state: navigation, saved progress and the running game.
final class AppState: ObservableObject {
    enum Route: Equatable {
        case splash, menu, modes, pipelineLevels, highScores, blades, themes, achievements, settings, howTo, privacy, game, results
    }

    @Published var route: Route = .splash {
        didSet {
            guard route != oldValue else { return }
            NSLog("[Flow] route %@ -> %@", "\(oldValue)", "\(route)")
            if AppState.uiTesting {
                let callers = Thread.callStackSymbols.dropFirst(1).prefix(6)
                    .map { $0.split(separator: " ").dropFirst(3).prefix(1).joined() }
                    .filter { !$0.isEmpty }
                    .joined(separator: "<")
                flow("\(oldValue)->\(route) by \(callers)")
            }
        }
    }
    /// Recent navigation events, exposed to UI tests only (see RootView).
    @Published private(set) var flowLog: [String] = []
    static let uiTesting = ProcessInfo.processInfo.arguments.contains("-uitesting")
    func flow(_ event: String) {
        guard AppState.uiTesting else { return }
        flowLog.append(event)
        if flowLog.count > 12 { flowLog.removeFirst(flowLog.count - 12) }
    }
    @Published var progress: PlayerProgress {
        didSet {
            store.save(progress)
            applySettings()
        }
    }
    @Published private(set) var session: GameSession?
    @Published private(set) var result: GameResult?
    @Published var lastMode: GameMode = .classic
    @Published var showPauseSettings = false

    private let store: ProgressStore
    private var lastLevel = 1

    init(store: ProgressStore = ProgressStore()) {
        self.store = store
        progress = store.load()
        if AppState.screenshotMode {
            progress = AppState.demoProgress(keepingSettingsOf: progress)
            TimeMode.durationOverride = 14
        }
        applySettings()
    }

    static var screenshotMode: Bool { ProcessInfo.processInfo.arguments.contains("-screenshots") }

    /// Populated progress for automated App Store screenshots.
    static func demoProgress(keepingSettingsOf p: PlayerProgress) -> PlayerProgress {
        var d = PlayerProgress()
        d.musicOn = false
        d.soundOn = false
        d.coins = 2480
        d.highScores = ["classic": 312, "time": 40, "pipeline": 188, "oneShot": 96]
        d.bestCombos = ["classic": 6, "time": 5, "pipeline": 4, "oneShot": 3]
        d.bestScoreEver = 312
        d.bestComboEver = 6
        d.totalFruitsSliced = 1834
        d.gamesPlayed = 57
        d.unlockedBlades = ["classic", "fire", "ice", "lightning", "rainbow"]
        d.selectedBlade = "fire"
        d.unlockedThemes = ["tropical", "sunset", "neon", "bamboo"]
        d.selectedTheme = "tropical"
        d.pipelineUnlocked = 9
        d.pipelineCompleted = Set(1...8)
        for l in 1...8 { d.pipelineStars[String(l)] = l % 3 + 1 }
        _ = d.refreshAchievements()
        return d
    }

    func applySettings() {
        AudioManager.shared.soundOn = progress.soundOn
        AudioManager.shared.musicOn = progress.musicOn
        HapticsManager.shared.enabled = progress.hapticsOn
    }

    func go(_ r: Route, sound: Bool = true) {
        if sound { AudioManager.shared.play(.click, volume: 0.7) }
        withAnimation(.easeInOut(duration: 0.25)) { route = r }
        if r != .game && r != .results { AudioManager.shared.playMusic(game: false) }
    }

    /// Splash finished: show the menu, then ask for consent and sign in to Game Center.
    func didFinishSplash() {
        go(.menu, sound: false)
        AudioManager.shared.playMusic(game: false)
        // UI tests skip consent, ads and Game Center so system prompts don't block automation.
        guard !ProcessInfo.processInfo.arguments.contains("-uitesting") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            AdMobManager.shared.start()
            GameCenterManager.shared.authenticate()
        }
    }

    // MARK: game flow

    func start(_ mode: GameMode, level: Int? = nil) {
        lastMode = mode
        if let level { lastLevel = level }
        let lvl = mode == .pipeline ? (level ?? lastLevel) : 1
        lastLevel = lvl
        let s = GameSession(mode: mode, level: lvl, best: progress.highScore(mode), blade: progress.blade,
                            theme: progress.theme, shake: progress.screenShakeOn)
        s.onFinished = { [weak self] session in self?.finish(session) }
        s.scene.autopilot = AppState.screenshotMode
        session = s
        result = nil
        UIApplication.shared.isIdleTimerDisabled = true
        AudioManager.shared.play(.start, volume: 0.8)
        AudioManager.shared.playMusic(game: true)
        withAnimation(.easeInOut(duration: 0.25)) { route = .game }
    }

    private func finish(_ s: GameSession) {
        guard s === session, route == .game else {
            flow("ignored finish \(s.mode.rawValue) at \(route)")
            return
        }
        NSLog("[Flow] finish mode=%@ route=%@", s.mode.rawValue, "\(route)")
        flow("finish \(s.mode.rawValue) at \(route)")
        let engine = s.scene.engine!
        var p = progress
        let score = engine.score.score
        let rec = p.record(mode: s.mode, score: score, fruits: engine.score.fruitsSliced, bestCombo: engine.score.bestCombo)
        var achievements = rec.achievements
        if s.mode == .pipeline && engine.pipelinePassed {
            p.completePipeline(level: s.level, stars: engine.pipelineStars)
            achievements += p.refreshAchievements()
        }
        progress = p
        GameCenterManager.shared.submit(score: score, mode: s.mode)
        GameCenterManager.shared.report(progress: p)
        InterstitialAdManager.shared.gameCompleted()
        let meta = MetaManager.shared
        meta.log(.gameCompleted(mode: s.mode, score: score, fruits: engine.score.fruitsSliced,
                                bestCombo: engine.score.bestCombo, newBest: rec.newBest && score > 0))
        if s.mode == .pipeline && engine.pipelinePassed {
            meta.log(.levelAchieved(level: s.level, stars: engine.pipelineStars))
        }
        achievements.forEach { meta.log(.achievementUnlocked($0)) }

        result = GameResult(mode: s.mode, score: score, previousBest: rec.previousBest, isNewBest: rec.newBest && score > 0,
                            fruitsSliced: engine.score.fruitsSliced, bestCombo: engine.score.bestCombo, coinsEarned: rec.coins,
                            reason: engine.overReason, pipelineLevel: s.mode == .pipeline ? s.level : nil,
                            pipelinePassed: engine.pipelinePassed, stars: engine.pipelineStars,
                            newAchievements: achievements.map { $0.title })
        if result?.isNewBest == true { AudioManager.shared.play(.highScore) }
        AudioManager.shared.setMusicDucked(true)
        session = nil
        UIApplication.shared.isIdleTimerDisabled = false
        withAnimation(.easeInOut(duration: 0.3)) { route = .results }
        NSLog("[Flow] finish done route=%@ result=%@", "\(route)", result == nil ? "nil" : "set")
    }

    /// Leaving Game Over is the one natural break where an interstitial may appear.
    func playAgain() {
        AudioManager.shared.play(.click, volume: 0.7)
        InterstitialAdManager.shared.showIfDue { [weak self] in
            guard let self else { return }
            AudioManager.shared.setMusicDucked(false)
            self.start(self.lastMode, level: self.lastLevel)
        }
    }

    func nextLevel() {
        AudioManager.shared.play(.click, volume: 0.7)
        let next = min(PipelineLevels.count, lastLevel + 1)
        InterstitialAdManager.shared.showIfDue { [weak self] in
            AudioManager.shared.setMusicDucked(false)
            self?.start(.pipeline, level: next)
        }
    }

    func leaveResults(to r: Route) {
        AudioManager.shared.play(.click, volume: 0.7)
        InterstitialAdManager.shared.showIfDue { [weak self] in
            AudioManager.shared.setMusicDucked(false)
            self?.go(r, sound: false)
        }
    }

    func quitGame() {
        NSLog("[Flow] quitGame")
        flow("quitGame")
        session?.stop()
        session = nil
        UIApplication.shared.isIdleTimerDisabled = false
        AudioManager.shared.setMusicDucked(false)
        go(.menu)
    }

    func restartGame() {
        session?.stop()
        start(lastMode, level: lastLevel)
    }

    // MARK: shop

    func select(blade: BladeType) {
        var p = progress
        guard p.buy(blade: blade) else { AudioManager.shared.play(.lifeLost); return }
        let wasLocked = !progress.unlockedBlades.contains(blade.rawValue)
        p.selectedBlade = blade.rawValue
        if wasLocked {
            MetaManager.shared.log(.coinsSpent(amount: blade.cost, itemType: "blade", itemID: blade.rawValue))
            p.refreshAchievements().forEach { MetaManager.shared.log(.achievementUnlocked($0)) }
            AudioManager.shared.play(.coin)
        } else {
            AudioManager.shared.play(.click)
        }
        progress = p
        GameCenterManager.shared.report(progress: p)
    }

    func select(theme: ThemeType) {
        var p = progress
        guard p.buy(theme: theme) else { AudioManager.shared.play(.lifeLost); return }
        if !progress.unlockedThemes.contains(theme.rawValue) {
            MetaManager.shared.log(.coinsSpent(amount: theme.cost, itemType: "theme", itemID: theme.rawValue))
            AudioManager.shared.play(.coin)
        } else {
            AudioManager.shared.play(.click)
        }
        p.selectedTheme = theme.rawValue
        progress = p
    }

    func resetProgress() {
        var fresh = PlayerProgress()
        fresh.musicOn = progress.musicOn
        fresh.soundOn = progress.soundOn
        fresh.hapticsOn = progress.hapticsOn
        fresh.screenShakeOn = progress.screenShakeOn
        progress = fresh
    }
}
