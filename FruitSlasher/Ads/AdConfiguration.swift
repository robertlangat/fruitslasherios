import Foundation

/// AdMob identifiers. Debug builds always use Google's official test units
/// (https://developers.google.com/admob/ios/test-ads) so real ads are never served
/// or clicked during development. Release builds use the production units.
enum AdConfiguration {
    static let appID = "ca-app-pub-8306955081407788~2879574386"

    #if DEBUG
    static let bannerID = "ca-app-pub-3940256099942544/2435281174"        // anchored adaptive banner (test)
    static let interstitialID = "ca-app-pub-3940256099942544/4411468910"  // interstitial (test)
    static let isTestMode = true
    #else
    static let bannerID = "ca-app-pub-8306955081407788/4990878198"
    static let interstitialID = "ca-app-pub-8306955081407788/4823357238"
    static let isTestMode = false
    #endif

    /// Interstitial frequency (see InterstitialPolicy).
    static let gamesBetweenInterstitials = 3
    static let minimumSecondsBetweenInterstitials: TimeInterval = 120
    static let minimumSecondsAfterLaunch: TimeInterval = 120
}
