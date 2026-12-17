import Foundation

// MARK: - Achievements

enum Achievement: String, CaseIterable, Codable, Identifiable {
    case firstSlice, slice100, slice1000, slice10000, combo5, score500, score1000, allBlades, allPipeline, games100

    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstSlice: return "First Cut"
        case .slice100: return "Fruit Fan"
        case .slice1000: return "Fruit Ninja-in-Training"
        case .slice10000: return "Orchard Destroyer"
        case .combo5: return "Combo Artist"
        case .score500: return "High Scorer"
        case .score1000: return "Score Legend"
        case .allBlades: return "Blade Collector"
        case .allPipeline: return "Pipeline Master"
        case .games100: return "Dedicated Slicer"
        }
    }

    var detail: String {
        switch self {
        case .firstSlice: return "Slice your first fruit."
        case .slice100: return "Slice 100 fruits."
        case .slice1000: return "Slice 1,000 fruits."
        case .slice10000: return "Slice 10,000 fruits."
        case .combo5: return "Slice 5 fruits in one swipe."
        case .score500: return "Score 500 points in one game."
        case .score1000: return "Score 1,000 points in one game."
        case .allBlades: return "Unlock every blade."
        case .allPipeline: return "Complete all Pipeline levels."
        case .games100: return "Play 100 games."
        }
    }

    /// Game Center achievement ID (create these in App Store Connect).
    var gameCenterID: String { "com.mobitech.fruitslasherios.achievement.\(rawValue.lowercased())" }

    /// Progress 0...1 from the player's lifetime stats.
    func progress(_ p: PlayerProgress) -> Double {
        func ratio(_ v: Int, _ target: Int) -> Double { min(1, Double(v) / Double(target)) }
        switch self {
        case .firstSlice: return ratio(p.totalFruitsSliced, 1)
        case .slice100: return ratio(p.totalFruitsSliced, 100)
        case .slice1000: return ratio(p.totalFruitsSliced, 1000)
        case .slice10000: return ratio(p.totalFruitsSliced, 10000)
        case .combo5: return ratio(p.bestComboEver, 5)
        case .score500: return ratio(p.bestScoreEver, 500)
        case .score1000: return ratio(p.bestScoreEver, 1000)
        case .allBlades: return ratio(p.unlockedBlades.count, BladeType.allCases.count)
        case .allPipeline: return ratio(p.pipelineCompleted.count, PipelineLevels.count)
        case .games100: return ratio(p.gamesPlayed, 100)
        }
    }
}

// MARK: - Saved progress

struct PlayerProgress: Codable, Equatable {
    var highScores: [String: Int] = [:]
    var bestCombos: [String: Int] = [:]
    var totalFruitsSliced = 0
    var gamesPlayed = 0
    var coins = 0
    var bestScoreEver = 0
    var bestComboEver = 0
    var unlockedBlades: Set<String> = [BladeType.classic.rawValue]
    var selectedBlade = BladeType.classic.rawValue
    var unlockedThemes: Set<String> = [ThemeType.tropical.rawValue]
    var selectedTheme = ThemeType.tropical.rawValue
    var unlockedAchievements: Set<String> = []
    /// Highest Pipeline level the player may start (1-based).
    var pipelineUnlocked = 1
    var pipelineCompleted: Set<Int> = []
    var pipelineStars: [String: Int] = [:]

    // Settings
    var musicOn = true
    var soundOn = true
    var hapticsOn = true
    var screenShakeOn = true
    var tutorialSeen = false

    func highScore(_ mode: GameMode) -> Int { highScores[mode.rawValue] ?? 0 }
    func bestCombo(_ mode: GameMode) -> Int { bestCombos[mode.rawValue] ?? 0 }
    func stars(level: Int) -> Int { pipelineStars[String(level)] ?? 0 }

    var blade: BladeType { BladeType(rawValue: selectedBlade) ?? .classic }
    var theme: ThemeType { ThemeType(rawValue: selectedTheme) ?? .tropical }

    // Explicit decoding with defaults so future fields never wipe saved progress.
    enum CodingKeys: String, CodingKey {
        case highScores, bestCombos, totalFruitsSliced, gamesPlayed, coins, bestScoreEver, bestComboEver
        case unlockedBlades, selectedBlade, unlockedThemes, selectedTheme, unlockedAchievements
        case pipelineUnlocked, pipelineCompleted, pipelineStars
        case musicOn, soundOn, hapticsOn, screenShakeOn, tutorialSeen
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PlayerProgress()
        highScores = try c.decodeIfPresent([String: Int].self, forKey: .highScores) ?? d.highScores
        bestCombos = try c.decodeIfPresent([String: Int].self, forKey: .bestCombos) ?? d.bestCombos
        totalFruitsSliced = try c.decodeIfPresent(Int.self, forKey: .totalFruitsSliced) ?? 0
        gamesPlayed = try c.decodeIfPresent(Int.self, forKey: .gamesPlayed) ?? 0
        coins = try c.decodeIfPresent(Int.self, forKey: .coins) ?? 0
        bestScoreEver = try c.decodeIfPresent(Int.self, forKey: .bestScoreEver) ?? 0
        bestComboEver = try c.decodeIfPresent(Int.self, forKey: .bestComboEver) ?? 0
        unlockedBlades = try c.decodeIfPresent(Set<String>.self, forKey: .unlockedBlades) ?? d.unlockedBlades
        selectedBlade = try c.decodeIfPresent(String.self, forKey: .selectedBlade) ?? d.selectedBlade
        unlockedThemes = try c.decodeIfPresent(Set<String>.self, forKey: .unlockedThemes) ?? d.unlockedThemes
        selectedTheme = try c.decodeIfPresent(String.self, forKey: .selectedTheme) ?? d.selectedTheme
        unlockedAchievements = try c.decodeIfPresent(Set<String>.self, forKey: .unlockedAchievements) ?? []
        pipelineUnlocked = try c.decodeIfPresent(Int.self, forKey: .pipelineUnlocked) ?? 1
        pipelineCompleted = try c.decodeIfPresent(Set<Int>.self, forKey: .pipelineCompleted) ?? []
        pipelineStars = try c.decodeIfPresent([String: Int].self, forKey: .pipelineStars) ?? [:]
        musicOn = try c.decodeIfPresent(Bool.self, forKey: .musicOn) ?? true
        soundOn = try c.decodeIfPresent(Bool.self, forKey: .soundOn) ?? true
        hapticsOn = try c.decodeIfPresent(Bool.self, forKey: .hapticsOn) ?? true
        screenShakeOn = try c.decodeIfPresent(Bool.self, forKey: .screenShakeOn) ?? true
        tutorialSeen = try c.decodeIfPresent(Bool.self, forKey: .tutorialSeen) ?? false
    }

    /// Applies a finished game. Returns the coins earned and achievements newly unlocked.
    @discardableResult
    mutating func record(mode: GameMode, score: Int, fruits: Int, bestCombo combo: Int) -> (coins: Int, newBest: Bool, previousBest: Int, achievements: [Achievement]) {
        let previous = highScore(mode)
        let newBest = score > previous
        if newBest { highScores[mode.rawValue] = score }
        if combo > bestCombo(mode) { bestCombos[mode.rawValue] = combo }
        totalFruitsSliced += fruits
        gamesPlayed += 1
        bestScoreEver = max(bestScoreEver, score)
        bestComboEver = max(bestComboEver, combo)
        let earned = PlayerProgress.coins(forScore: score)
        coins += earned
        return (earned, newBest, previous, refreshAchievements())
    }

    static func coins(forScore score: Int) -> Int { max(0, score) }

    /// Marks completed achievements; returns the ones unlocked by this call.
    mutating func refreshAchievements() -> [Achievement] {
        var fresh: [Achievement] = []
        for a in Achievement.allCases where !unlockedAchievements.contains(a.rawValue) && a.progress(self) >= 1 {
            unlockedAchievements.insert(a.rawValue)
            fresh.append(a)
        }
        return fresh
    }

    mutating func completePipeline(level: Int, stars: Int) {
        pipelineCompleted.insert(level)
        pipelineStars[String(level)] = max(self.stars(level: level), stars)
        pipelineUnlocked = min(PipelineLevels.count, max(pipelineUnlocked, level + 1))
    }

    /// Spends coins on a blade. Returns false if locked behind more coins.
    mutating func buy(blade: BladeType) -> Bool {
        if unlockedBlades.contains(blade.rawValue) { return true }
        guard coins >= blade.cost else { return false }
        coins -= blade.cost
        unlockedBlades.insert(blade.rawValue)
        return true
    }

    mutating func buy(theme: ThemeType) -> Bool {
        if unlockedThemes.contains(theme.rawValue) { return true }
        guard coins >= theme.cost else { return false }
        coins -= theme.cost
        unlockedThemes.insert(theme.rawValue)
        return true
    }
}

/// Persists progress in UserDefaults as JSON.
final class ProgressStore {
    static let key = "fruitslasher.progress.v1"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func load() -> PlayerProgress {
        guard let data = defaults.data(forKey: Self.key),
              let p = try? JSONDecoder().decode(PlayerProgress.self, from: data) else { return PlayerProgress() }
        return p
    }

    func save(_ p: PlayerProgress) {
        if let data = try? JSONEncoder().encode(p) { defaults.set(data, forKey: Self.key) }
    }
}
