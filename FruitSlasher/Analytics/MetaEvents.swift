import Foundation

/// A Meta App Event, described without the SDK so it can be unit tested.
/// Names and parameter keys are Meta's standard event identifiers where one exists.
struct MetaEvent: Equatable {
    let name: String
    let parameters: [String: String]
    let valueToSum: Double?

    /// A finished game in any mode (custom event).
    static func gameCompleted(mode: GameMode, score: Int, fruits: Int, bestCombo: Int, newBest: Bool) -> MetaEvent {
        MetaEvent(name: "game_completed",
                  parameters: ["mode": mode.rawValue,
                               "score": String(score),
                               "fruits_sliced": String(fruits),
                               "best_combo": String(bestCombo),
                               "new_best": newBest ? "1" : "0"],
                  valueToSum: Double(score))
    }

    /// Standard "Achieve Level": a Pipeline level cleared.
    static func levelAchieved(level: Int, stars: Int) -> MetaEvent {
        MetaEvent(name: "fb_mobile_level_achieved",
                  parameters: ["fb_level": String(level), "stars": String(stars)],
                  valueToSum: nil)
    }

    /// Standard "Unlock Achievement".
    static func achievementUnlocked(_ achievement: Achievement) -> MetaEvent {
        MetaEvent(name: "fb_mobile_achievement_unlocked",
                  parameters: ["fb_description": achievement.title, "fb_content_id": achievement.rawValue],
                  valueToSum: nil)
    }

    /// Standard "Spend Credits": in-game coins spent on a blade or theme (no real money).
    static func coinsSpent(amount: Int, itemType: String, itemID: String) -> MetaEvent {
        MetaEvent(name: "fb_mobile_spent_credits",
                  parameters: ["fb_content_type": itemType, "fb_content_id": itemID],
                  valueToSum: Double(amount))
    }

    /// Standard "Ad Impression" for the interstitial shown between games.
    static func adImpression(format: String) -> MetaEvent {
        MetaEvent(name: "AdImpression", parameters: ["ad_type": format], valueToSum: nil)
    }
}
