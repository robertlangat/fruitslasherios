import Foundation
import GoogleMobileAds
import UIKit

/// Preloads interstitials and shows one at a natural break (leaving the Game Over screen)
/// only when `InterstitialPolicy` allows it. If no ad is ready the game continues at once.
final class InterstitialAdManager: NSObject, FullScreenContentDelegate {
    static let shared = InterstitialAdManager()

    private var ad: InterstitialAd?
    private var loading = false
    private var afterAd: (() -> Void)?
    private(set) var policy = InterstitialPolicy(gamesBetweenAds: AdConfiguration.gamesBetweenInterstitials,
                                                 minimumInterval: AdConfiguration.minimumSecondsBetweenInterstitials,
                                                 minimumTimeAfterLaunch: AdConfiguration.minimumSecondsAfterLaunch)

    func preload() {
        guard AdMobManager.shared.isReady, ad == nil, !loading else { return }
        loading = true
        Task {
            do {
                let loaded = try await InterstitialAd.load(with: AdConfiguration.interstitialID, request: Request())
                DispatchQueue.main.async {
                    loaded.fullScreenContentDelegate = self
                    self.ad = loaded
                    self.loading = false
                }
            } catch {
                print("[Ads] interstitial failed: \(error.localizedDescription)")
                DispatchQueue.main.async {
                    self.loading = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 30) { self.preload() }
                }
            }
        }
    }

    /// Counts a finished game toward the frequency cap.
    func gameCompleted() { policy.gameCompleted() }

    /// Shows an interstitial if one is due and ready, then runs `then`. Otherwise runs `then` immediately.
    func showIfDue(then: @escaping () -> Void) {
        let now = ProcessInfo.processInfo.systemUptime
        guard policy.shouldShow(now: now, launchTime: AdMobManager.shared.launchUptime),
              let ad, let root = UIApplication.topViewController() else {
            then()
            return
        }
        policy.isShowing = true
        policy.didShow(now: now)
        afterAd = then
        AudioManager.shared.pauseAll()
        ad.present(from: root)
    }

    private func finish() {
        policy.isShowing = false
        ad = nil
        AudioManager.shared.resumeMusic()
        let next = afterAd
        afterAd = nil
        next?()
        preload()
    }

    func adDidRecordImpression(_ ad: FullScreenPresentingAd) {
        DispatchQueue.main.async { MetaManager.shared.log(.adImpression(format: "interstitial")) }
    }

    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        DispatchQueue.main.async { self.finish() }
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        print("[Ads] present failed: \(error.localizedDescription)")
        DispatchQueue.main.async { self.finish() }
    }
}
