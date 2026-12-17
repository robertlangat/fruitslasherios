import Foundation

/// When an interstitial may appear: after every N finished games, with a minimum gap,
/// never soon after launch, and never while one is already showing.
struct InterstitialPolicy {
    var gamesBetweenAds = 3
    var minimumInterval: TimeInterval = 120
    var minimumTimeAfterLaunch: TimeInterval = 120

    private(set) var gamesSinceLastAd = 0
    private(set) var lastAdTime: TimeInterval?
    var isShowing = false

    mutating func gameCompleted() { gamesSinceLastAd += 1 }

    func shouldShow(now: TimeInterval, launchTime: TimeInterval) -> Bool {
        guard !isShowing else { return false }
        guard gamesSinceLastAd >= gamesBetweenAds else { return false }
        guard now - launchTime >= minimumTimeAfterLaunch else { return false }
        if let last = lastAdTime, now - last < minimumInterval { return false }
        return true
    }

    mutating func didShow(now: TimeInterval) {
        lastAdTime = now
        gamesSinceLastAd = 0
    }
}
