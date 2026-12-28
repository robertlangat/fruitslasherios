import Foundation
import GoogleMobileAds
import UIKit

/// Starts the Google Mobile Ads SDK after consent and owns the single shared banner,
/// so moving between menu screens never triggers extra banner requests.
final class AdMobManager: ObservableObject {
    static let shared = AdMobManager()

    @Published private(set) var isReady = false
    @Published private(set) var bannerLoaded = false
    @Published private(set) var bannerHeight: CGFloat = 0

    /// Uptime when the app launched (used to keep interstitials away from launch).
    let launchUptime = ProcessInfo.processInfo.systemUptime
    private var started = false
    private var banner: BannerView?
    private let bannerDelegate = BannerDelegate()

    func start() {
        guard !started else { return }
        started = true
        ConsentManager.shared.gatherConsent { [weak self] canRequest in
            // Meta settings must be in place before any ad request (Audience Network bids through AdMob).
            MetaManager.shared.applyPrivacy(canRequestAds: canRequest)
            guard canRequest else { return }
            self?.startSDK()
        }
    }

    private func startSDK() {
        MobileAds.shared.start(completionHandler: nil)
        isReady = true
        InterstitialAdManager.shared.preload()
    }

    /// The one banner instance, created and loaded on first use.
    func sharedBanner(width: CGFloat) -> BannerView? {
        guard isReady else { return nil }
        if let banner { return banner }
        let size = largeAnchoredAdaptiveBanner(width: width)
        let b = BannerView(adSize: size)
        b.adUnitID = AdConfiguration.bannerID
        b.rootViewController = UIApplication.topViewController()
        bannerDelegate.onLoad = { [weak self] loaded in
            DispatchQueue.main.async {
                self?.bannerLoaded = loaded
                self?.bannerHeight = loaded ? size.size.height : 0
            }
        }
        b.delegate = bannerDelegate
        b.load(Request())
        banner = b
        return b
    }

    func expectedBannerHeight(width: CGFloat) -> CGFloat {
        largeAnchoredAdaptiveBanner(width: width).size.height
    }
}

private final class BannerDelegate: NSObject, BannerViewDelegate {
    var onLoad: ((Bool) -> Void)?

    func bannerViewDidReceiveAd(_ bannerView: BannerView) { onLoad?(true) }

    func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
        print("[Ads] banner failed: \(error.localizedDescription)")
        onLoad?(false)
    }
}
