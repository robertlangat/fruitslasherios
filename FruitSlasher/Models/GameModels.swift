import SwiftUI
import UIKit

// MARK: - Game modes

enum GameMode: String, CaseIterable, Codable, Identifiable {
    case classic, time, pipeline, oneShot

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "Classic"
        case .time: return "Time"
        case .pipeline: return "Pipeline"
        case .oneShot: return "One Shot"
        }
    }

    var tagline: String {
        switch self {
        case .classic: return "3 lives. Miss a fruit, lose a life. Bombs end the game."
        case .time: return "60 seconds. Time fruit adds 10 s, bombs cost 5 s."
        case .pipeline: return "Clear fruit formations level by level and unlock new stages."
        case .oneShot: return "One life. Miss a single fruit and it's over."
        }
    }

    var symbol: String {
        switch self {
        case .classic: return "heart.fill"
        case .time: return "timer"
        case .pipeline: return "square.grid.3x3.fill"
        case .oneShot: return "scope"
        }
    }

    var accent: Color {
        switch self {
        case .classic: return Brand.lime
        case .time: return Brand.gold
        case .pipeline: return Brand.mango
        case .oneShot: return Brand.magenta
        }
    }

    /// Game Center leaderboard ID (create these in App Store Connect).
    var leaderboardID: String { "com.mobitech.fruitslasherios.leaderboard.\(rawValue.lowercased())" }

    /// Power-ups that can appear in this mode.
    var allowedPowerUps: [PowerUpType] {
        switch self {
        case .classic: return [.golden, .frozen, .double, .frenzy, .extraLife, .shield]
        case .time: return [.golden, .frozen, .double, .frenzy, .timeBonus, .shield]
        case .pipeline: return [.golden, .frozen, .double, .shield]
        case .oneShot: return [.golden, .frozen, .double, .shield]
        }
    }
}

// MARK: - Fruit

enum FruitType: String, CaseIterable, Codable {
    case watermelon, pineapple, orange, banana, coconut, apple, mango, strawberry, kiwi, lemon
    case dragonfruit, papaya, peach, grapes, pear, avocado, pomegranate

    var displayName: String {
        switch self {
        case .dragonfruit: return "Dragon fruit"
        default: return rawValue.capitalized
        }
    }

    var texture: String { "fruit_\(rawValue)" }
    var halfA: String { "fruit_\(rawValue)_a" }
    var halfB: String { "fruit_\(rawValue)_b" }

    /// Size relative to the base fruit size.
    var sizeScale: CGFloat {
        switch self {
        case .watermelon: return 1.3
        case .pineapple, .coconut, .papaya, .dragonfruit: return 1.1
        case .strawberry, .kiwi, .lemon: return 0.85
        default: return 1.0
        }
    }

    var juice: UIColor {
        switch self {
        case .watermelon: return UIColor(red: 0.94, green: 0.2, blue: 0.27, alpha: 1)
        case .pineapple: return UIColor(red: 1, green: 0.89, blue: 0.31, alpha: 1)
        case .orange: return UIColor(red: 1, green: 0.59, blue: 0.1, alpha: 1)
        case .banana: return UIColor(red: 1, green: 0.96, blue: 0.78, alpha: 1)
        case .coconut: return UIColor(red: 0.94, green: 0.94, blue: 0.92, alpha: 1)
        case .apple: return UIColor(red: 1, green: 0.94, blue: 0.75, alpha: 1)
        case .mango: return UIColor(red: 1, green: 0.71, blue: 0.12, alpha: 1)
        case .strawberry: return UIColor(red: 0.92, green: 0.16, blue: 0.24, alpha: 1)
        case .kiwi: return UIColor(red: 0.59, green: 0.84, blue: 0.24, alpha: 1)
        case .lemon: return UIColor(red: 1, green: 0.94, blue: 0.35, alpha: 1)
        case .dragonfruit: return UIColor(red: 1, green: 0.47, blue: 0.7, alpha: 1)
        case .papaya: return UIColor(red: 1, green: 0.55, blue: 0.27, alpha: 1)
        case .peach: return UIColor(red: 1, green: 0.7, blue: 0.47, alpha: 1)
        case .grapes: return UIColor(red: 0.59, green: 0.27, blue: 0.67, alpha: 1)
        case .pear: return UIColor(red: 0.94, green: 0.96, blue: 0.75, alpha: 1)
        case .avocado: return UIColor(red: 0.75, green: 0.86, blue: 0.43, alpha: 1)
        case .pomegranate: return UIColor(red: 0.82, green: 0.12, blue: 0.24, alpha: 1)
        }
    }
}

// MARK: - Power-ups

enum PowerUpType: String, CaseIterable, Codable {
    case golden, frozen, double, frenzy, extraLife, timeBonus, shield

    var title: String {
        switch self {
        case .golden: return "Golden Fruit"
        case .frozen: return "Frozen Fruit"
        case .double: return "Double Points"
        case .frenzy: return "Frenzy"
        case .extraLife: return "Extra Life"
        case .timeBonus: return "Time Fruit"
        case .shield: return "Shield"
        }
    }

    var effect: String {
        switch self {
        case .golden: return "+50 bonus points"
        case .frozen: return "Slows everything for 5 seconds"
        case .double: return "Double points for 10 seconds"
        case .frenzy: return "Launches a burst of fruit"
        case .extraLife: return "Restores one life (Classic)"
        case .timeBonus: return "+10 seconds (Time)"
        case .shield: return "Blocks the next bomb"
        }
    }

    var texture: String {
        switch self {
        case .extraLife: return "power_life"
        case .timeBonus: return "power_time"
        default: return "power_\(rawValue)"
        }
    }

    var halfA: String { texture + "_a" }
    var halfB: String { texture + "_b" }
    var iconAsset: String { "icon_" + texture }

    var color: UIColor {
        switch self {
        case .golden: return UIColor(red: 1, green: 0.78, blue: 0.16, alpha: 1)
        case .frozen: return UIColor(red: 0.35, green: 0.78, blue: 1, alpha: 1)
        case .double: return UIColor(red: 1, green: 0.35, blue: 0.78, alpha: 1)
        case .frenzy: return UIColor(red: 1, green: 0.47, blue: 0.12, alpha: 1)
        case .extraLife: return UIColor(red: 0.92, green: 0.16, blue: 0.27, alpha: 1)
        case .timeBonus: return UIColor(red: 0.31, green: 0.86, blue: 0.47, alpha: 1)
        case .shield: return UIColor(red: 0.35, green: 0.47, blue: 1, alpha: 1)
        }
    }

    /// Seconds a timed effect lasts (0 = instant).
    var duration: TimeInterval {
        switch self {
        case .frozen: return 5
        case .double: return 10
        default: return 0
        }
    }
}

// MARK: - Blades

enum BladeType: String, CaseIterable, Codable, Identifiable {
    case classic, fire, ice, lightning, rainbow, neon, golden, galaxy, shadow, plasma

    var id: String { rawValue }
    var title: String { rawValue.capitalized + " Blade" }

    /// Coins needed to unlock. All blades are earned through play.
    var cost: Int {
        switch self {
        case .classic: return 0
        case .fire: return 150
        case .ice: return 250
        case .lightning: return 400
        case .rainbow: return 600
        case .neon: return 800
        case .golden: return 1200
        case .galaxy: return 1600
        case .shadow: return 2000
        case .plasma: return 2500
        }
    }

    var core: UIColor {
        switch self {
        case .classic: return .white
        case .fire: return UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 1)
        case .ice: return UIColor(red: 0.88, green: 0.97, blue: 1, alpha: 1)
        case .lightning: return UIColor(red: 1, green: 1, blue: 0.75, alpha: 1)
        case .rainbow: return .white
        case .neon: return UIColor(red: 1, green: 0.85, blue: 1, alpha: 1)
        case .golden: return UIColor(red: 1, green: 0.95, blue: 0.7, alpha: 1)
        case .galaxy: return UIColor(red: 0.92, green: 0.85, blue: 1, alpha: 1)
        case .shadow: return UIColor(red: 0.3, green: 0.25, blue: 0.35, alpha: 1)
        case .plasma: return UIColor(red: 0.85, green: 1, blue: 0.95, alpha: 1)
        }
    }

    var glow: UIColor {
        switch self {
        case .classic: return UIColor(red: 0.71, green: 0.95, blue: 0.29, alpha: 1)
        case .fire: return UIColor(red: 1, green: 0.35, blue: 0.05, alpha: 1)
        case .ice: return UIColor(red: 0.35, green: 0.8, blue: 1, alpha: 1)
        case .lightning: return UIColor(red: 1, green: 0.9, blue: 0.1, alpha: 1)
        case .rainbow: return UIColor(red: 1, green: 0.3, blue: 0.5, alpha: 1)
        case .neon: return UIColor(red: 1, green: 0.2, blue: 0.9, alpha: 1)
        case .golden: return UIColor(red: 1, green: 0.75, blue: 0.1, alpha: 1)
        case .galaxy: return UIColor(red: 0.45, green: 0.25, blue: 1, alpha: 1)
        case .shadow: return UIColor(red: 0.08, green: 0.05, blue: 0.12, alpha: 1)
        case .plasma: return UIColor(red: 0.1, green: 1, blue: 0.75, alpha: 1)
        }
    }

    /// Particle texture name in the sprite atlas.
    var particleTexture: String {
        switch self {
        case .galaxy, .golden, .ice: return "fx_star"
        default: return "fx_dot"
        }
    }

    var swiftUIGradient: [Color] {
        if self == .rainbow { return [.red, .orange, .yellow, .green, .blue, .purple] }
        return [Color(glow), Color(core), Color(glow)]
    }
}

// MARK: - Background themes

enum ThemeType: String, CaseIterable, Codable, Identifiable {
    case tropical, kitchen, bamboo, sunset, neon, jungle, frozen, volcano

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tropical: return "Tropical Paradise"
        case .kitchen: return "Wooden Kitchen"
        case .bamboo: return "Bamboo Forest"
        case .sunset: return "Sunset Beach"
        case .neon: return "Neon Night"
        case .jungle: return "Jungle Adventure"
        case .frozen: return "Frozen World"
        case .volcano: return "Volcano Island"
        }
    }

    var imageName: String { "bg_\(rawValue)" }

    var cost: Int {
        switch self {
        case .tropical: return 0
        case .kitchen: return 100
        case .bamboo: return 200
        case .sunset: return 300
        case .neon: return 450
        case .jungle: return 600
        case .frozen: return 800
        case .volcano: return 1000
        }
    }
}

// MARK: - Brand

enum Brand {
    static let lime = Color(red: 0.71, green: 0.95, blue: 0.29)
    static let mango = Color(red: 1, green: 0.54, blue: 0.12)
    static let magenta = Color(red: 1, green: 0.24, blue: 0.5)
    static let gold = Color(red: 1, green: 0.84, blue: 0.25)
    static let cream = Color(red: 1, green: 0.96, blue: 0.88)
    static let ink = Color(red: 0.09, green: 0.05, blue: 0.12)
    static let night = Color(red: 0.06, green: 0.18, blue: 0.24)
    static let danger = Color(red: 1, green: 0.27, blue: 0.22)

    static func display(_ size: CGFloat) -> Font { .custom("ArchivoBlack-Regular", size: size) }
}

// MARK: - Results

struct GameResult: Equatable {
    var mode: GameMode
    var score: Int
    var previousBest: Int
    var isNewBest: Bool
    var fruitsSliced: Int
    var bestCombo: Int
    var coinsEarned: Int
    var reason: String
    var pipelineLevel: Int?
    var pipelinePassed: Bool = false
    var stars: Int = 0
    var newAchievements: [String] = []
}
