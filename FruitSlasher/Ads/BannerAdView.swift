import GoogleMobileAds
import SwiftUI
import UIKit

/// Bottom banner for menu screens. Reserves its height only when an ad has loaded,
/// sits inside the safe area, and is separated from buttons to avoid accidental taps.
struct BannerAdView: View {
    @ObservedObject private var ads = AdMobManager.shared

    var body: some View {
        GeometryReader { geo in
            if ads.isReady {
                BannerHost(width: geo.size.width)
                    .frame(width: geo.size.width, height: ads.bannerHeight)
            }
        }
        .frame(height: ads.bannerLoaded ? ads.bannerHeight : 0)
        .padding(.top, ads.bannerLoaded ? 8 : 0)
        .background(Color.black.opacity(ads.bannerLoaded ? 0.35 : 0))
        .accessibilityIdentifier("bannerAd")
    }
}

private struct BannerHost: UIViewRepresentable {
    let width: CGFloat

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .clear
        attach(to: container)
        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) { attach(to: uiView) }

    private func attach(to container: UIView) {
        guard width > 0, let banner = AdMobManager.shared.sharedBanner(width: width) else { return }
        if banner.superview !== container {
            banner.removeFromSuperview()
            banner.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(banner)
            NSLayoutConstraint.activate([
                banner.centerXAnchor.constraint(equalTo: container.centerXAnchor),
                banner.topAnchor.constraint(equalTo: container.topAnchor),
            ])
        }
        if banner.rootViewController == nil { banner.rootViewController = UIApplication.topViewController() }
    }
}
