import GameKit
import UIKit

extension UIApplication {
    /// The view controller currently on top, used to present ads, consent and Game Center.
    static func topViewController() -> UIViewController? {
        let scenes = shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap { $0.windows }.first { $0.isKeyWindow } ?? scenes.first?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

/// Game Center sign-in, leaderboards and achievements. Everything also works locally
/// when the player isn't signed in.
final class GameCenterManager: NSObject, ObservableObject, GKGameCenterControllerDelegate {
    static let shared = GameCenterManager()

    @Published private(set) var isAuthenticated = false
    private var started = false

    func authenticate() {
        guard !started else { return }
        started = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, error in
            DispatchQueue.main.async {
                if let viewController {
                    UIApplication.topViewController()?.present(viewController, animated: true)
                }
                self?.isAuthenticated = GKLocalPlayer.local.isAuthenticated
                if let error { print("[GameCenter] \(error.localizedDescription)") }
            }
        }
    }

    func submit(score: Int, mode: GameMode) {
        guard GKLocalPlayer.local.isAuthenticated else { return }
        GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [mode.leaderboardID]) { error in
            if let error { print("[GameCenter] score: \(error.localizedDescription)") }
        }
    }

    func report(progress: PlayerProgress) {
        guard GKLocalPlayer.local.isAuthenticated else { return }
        let list: [GKAchievement] = Achievement.allCases.map { a in
            let g = GKAchievement(identifier: a.gameCenterID)
            g.percentComplete = a.progress(progress) * 100
            g.showsCompletionBanner = true
            return g
        }
        GKAchievement.report(list) { error in
            if let error { print("[GameCenter] achievements: \(error.localizedDescription)") }
        }
    }

    func showDashboard(leaderboards: Bool) {
        guard GKLocalPlayer.local.isAuthenticated else {
            started = false
            authenticate()
            return
        }
        let vc = GKGameCenterViewController(state: leaderboards ? .leaderboards : .achievements)
        vc.gameCenterDelegate = self
        UIApplication.topViewController()?.present(vc, animated: true)
    }

    func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        gameCenterViewController.dismiss(animated: true)
    }
}

/// Store links. Fill in the App Store ID once the app record exists in App Store Connect.
enum AppLinks {
    static let appStoreID: String? = "6848608329"
    static var appStoreURL: URL? {
        appStoreID.flatMap { URL(string: "https://apps.apple.com/app/id\($0)") }
    }
    static let privacyPolicy = URL(string: "https://github.com/robertlangat/fruitslasherios/blob/main/PRIVACY.md")!
    static var shareText: String {
        if let url = appStoreURL { return "I'm slicing fruit in FruitSlasher! Can you beat my score? \(url.absoluteString)" }
        return "I'm slicing fruit in FruitSlasher on iPhone! Can you beat my score?"
    }
}
