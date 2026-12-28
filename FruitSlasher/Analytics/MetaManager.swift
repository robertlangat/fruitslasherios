import AppTrackingTransparency
import FacebookCore
import FBAudienceNetwork
import UIKit

/// Meta (Facebook) SDK integration:
/// - App Events (installs, launches and gameplay events) to measure Facebook/Instagram ad campaigns.
/// - The advertiser-tracking flag Meta Audience Network needs when it bids through AdMob mediation.
///
/// Nothing is sent before the player has answered the consent form (UMP) and Apple's tracking prompt:
/// automatic logging and advertiser-ID collection are off in Info.plist and are switched on here.
final class MetaManager {
    static let shared = MetaManager()

    private(set) var isConfigured = false
    private(set) var eventsEnabled = false

    /// The Meta App ID from Info.plist, if one has been set.
    static var appID: String? {
        guard let id = Bundle.main.object(forInfoDictionaryKey: "FacebookAppID") as? String,
              !id.isEmpty, id.allSatisfy(\.isNumber) else { return nil }
        return id
    }

    private static var hasClientToken: Bool {
        guard let token = Bundle.main.object(forInfoDictionaryKey: "FacebookClientToken") as? String else { return false }
        return !token.isEmpty && !token.hasPrefix("$(")
    }

    /// Called from `application(_:didFinishLaunchingWithOptions:)`.
    func configure(application: UIApplication, launchOptions: [UIApplication.LaunchOptionsKey: Any]?) {
        guard !ProcessInfo.processInfo.arguments.contains("-uitesting") else { return }
        guard Self.appID != nil, Self.hasClientToken else {
            print("[Meta] FacebookAppID / FacebookClientToken not set; Meta SDK disabled")
            return
        }
        ApplicationDelegate.shared.application(application, didFinishLaunchingWithOptions: launchOptions)
        isConfigured = true
    }

    /// Applies the player's privacy choices. Call after the consent form and tracking prompt,
    /// before the Google Mobile Ads SDK starts, and again whenever the choices change.
    func applyPrivacy(canRequestAds: Bool) {
        let trackingAllowed = ATTrackingManager.trackingAuthorizationStatus == .authorized
        // Meta Audience Network (via AdMob mediation) needs this before ads are requested.
        FBAdSettings.setAdvertiserTrackingEnabled(trackingAllowed)

        guard isConfigured else { return }
        if #unavailable(iOS 17) {
            // From iOS 17 the SDK reads the tracking status itself.
            Settings.shared.isAdvertiserTrackingEnabled = trackingAllowed
        }
        Settings.shared.isAdvertiserIDCollectionEnabled = canRequestAds && trackingAllowed
        Settings.shared.isAutoLogAppEventsEnabled = canRequestAds
        let wasEnabled = eventsEnabled
        eventsEnabled = canRequestAds
        if canRequestAds && !wasEnabled {
            // Automatic logging was off at launch, so record this session's activation now.
            AppEvents.shared.activateApp()
        }
    }

    func log(_ event: MetaEvent) {
        guard eventsEnabled else { return }
        var params: [AppEvents.ParameterName: Any] = [:]
        for (key, value) in event.parameters { params[AppEvents.ParameterName(key)] = value }
        if let value = event.valueToSum {
            AppEvents.shared.logEvent(AppEvents.Name(event.name), valueToSum: value, parameters: params)
        } else {
            AppEvents.shared.logEvent(AppEvents.Name(event.name), parameters: params)
        }
    }
}
