import AppTrackingTransparency
import Foundation
import UIKit
import UserMessagingPlatform

/// Google User Messaging Platform (GDPR/US-state consent) followed by Apple's
/// App Tracking Transparency prompt. Ads are only requested once consent allows it;
/// if the player declines tracking, AdMob serves non-personalised ads.
final class ConsentManager: ObservableObject {
    static let shared = ConsentManager()

    @Published private(set) var privacyOptionsRequired = false
    @Published private(set) var finished = false

    var canRequestAds: Bool { ConsentInformation.shared.canRequestAds }

    /// Runs the consent flow once per launch.
    func gatherConsent(completion: @escaping (Bool) -> Void) {
        let parameters = RequestParameters()
        ConsentInformation.shared.requestConsentInfoUpdate(with: parameters) { [weak self] updateError in
            if let updateError { print("[Consent] update: \(updateError.localizedDescription)") }
            DispatchQueue.main.async {
                Task {
                    do {
                        try await ConsentForm.loadAndPresentIfRequired(from: UIApplication.topViewController())
                    } catch {
                        print("[Consent] form: \(error.localizedDescription)")
                    }
                    await self?.requestTrackingIfNeeded()
                    DispatchQueue.main.async {
                        self?.privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
                        self?.finished = true
                        completion(ConsentInformation.shared.canRequestAds)
                    }
                }
            }
        }
    }

    /// Shows Apple's tracking prompt if it hasn't been answered yet.
    func requestTrackingIfNeeded() async {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        // The prompt only appears while the app is active.
        try? await Task.sleep(nanoseconds: 400_000_000)
        _ = await ATTrackingManager.requestTrackingAuthorization()
    }

    /// "Ad privacy choices" button in Settings (shown only when required, e.g. in the EEA/UK).
    func presentPrivacyOptions() {
        Task {
            do {
                try await ConsentForm.presentPrivacyOptionsForm(from: UIApplication.topViewController())
            } catch {
                print("[Consent] privacy options: \(error.localizedDescription)")
            }
            DispatchQueue.main.async {
                MetaManager.shared.applyPrivacy(canRequestAds: ConsentInformation.shared.canRequestAds)
            }
        }
    }
}
