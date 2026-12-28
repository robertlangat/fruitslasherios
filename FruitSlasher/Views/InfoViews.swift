import SwiftUI

// MARK: - Settings

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    var embedded = false
    @ObservedObject private var consent = ConsentManager.shared
    @State private var confirmReset = false

    var body: some View {
        if embedded {
            ZStack {
                Brand.night.ignoresSafeArea()
                ScrollView { content.padding(18) }
            }
        } else {
            ScreenScaffold(title: "Settings") { content }
        }
    }

    private var content: some View {
        VStack(spacing: 14) {
            Card {
                VStack(spacing: 4) {
                    toggle("Background music", "music.note", \.musicOn)
                    toggle("Sound effects", "speaker.wave.2.fill", \.soundOn)
                    toggle("Haptic feedback", "iphone.radiowaves.left.and.right", \.hapticsOn)
                    toggle("Screen shake", "waveform.path", \.screenShakeOn)
                }
            }
            if consent.privacyOptionsRequired {
                Button { ConsentManager.shared.presentPrivacyOptions() } label: { Label("AD PRIVACY CHOICES", systemImage: "hand.raised.fill") }
                    .buttonStyle(ArcadeButtonStyle())
            }
            if !embedded {
                Button { app.go(.privacy) } label: { Label("PRIVACY POLICY", systemImage: "doc.text.fill") }
                    .buttonStyle(ArcadeButtonStyle())
                Button { app.go(.howTo) } label: { Label("HOW TO PLAY", systemImage: "questionmark.circle.fill") }
                    .buttonStyle(ArcadeButtonStyle())
                Button { confirmReset = true } label: { Label("RESET PROGRESS", systemImage: "arrow.counterclockwise") }
                    .buttonStyle(ArcadeButtonStyle(fill: Brand.danger, text: .white))
                    .confirmationDialog("Reset all scores, coins, blades and themes?", isPresented: $confirmReset, titleVisibility: .visible) {
                        Button("Reset everything", role: .destructive) { app.resetProgress() }
                        Button("Cancel", role: .cancel) {}
                    }
            }
            Text("FruitSlasher \(Bundle.main.versionString)\nOriginal art and sound. Font: Archivo Black (SIL OFL 1.1).\(AdConfiguration.isTestMode ? "\nTest ads enabled (debug build)." : "")")
                .font(.caption).foregroundColor(.white.opacity(0.7)).multilineTextAlignment(.center)
        }
    }

    private func toggle(_ title: String, _ icon: String, _ key: WritableKeyPath<PlayerProgress, Bool>) -> some View {
        Toggle(isOn: Binding(get: { app.progress[keyPath: key] }, set: { app.progress[keyPath: key] = $0; AudioManager.shared.play(.click, volume: 0.6) })) {
            Label(title, systemImage: icon).font(.body.weight(.semibold)).foregroundColor(Brand.cream)
        }
        .tint(Brand.lime)
        .padding(.vertical, 6)
    }
}

extension Bundle {
    var versionString: String {
        let v = infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let b = infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }
}

// MARK: - How to play

struct HowToPlayView: View {
    var body: some View {
        ScreenScaffold(title: "How to Play") {
            section("SWIPE TO SLICE", Brand.lime, "Drag across flying fruit. Fast swipes count along their whole path, and you can use several fingers at once. Each fruit scores once.")
            section("COMBOS", Brand.gold, "Slice several fruits in one swipe: 2 = 3 pts, 3 = 6, 4 = 10, 5 = 15, 6+ = 25 and up. Cut straight through the centre at speed for a CRITICAL +10.")
            section("BOMBS", Brand.danger, "Black, spiky and ringed in red. In Classic, One Shot and Pipeline a bomb ends the run; in Time mode it costs 5 seconds. A shield blocks one bomb.")
            Card(accent: Brand.magenta) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("POWER-UPS").font(Brand.display(18)).foregroundColor(Brand.magenta)
                    ForEach(PowerUpType.allCases, id: \.self) { p in
                        HStack(spacing: 12) {
                            Image(p.iconAsset).resizable().frame(width: 40, height: 40)
                            VStack(alignment: .leading) {
                                Text(p.title).font(.subheadline.weight(.heavy)).foregroundColor(Brand.cream)
                                Text(p.effect).font(.footnote.weight(.semibold)).foregroundColor(.white.opacity(0.8))
                            }
                        }
                    }
                }
            }
            ForEach(GameMode.allCases) { m in section(m.title.uppercased(), m.accent, m.tagline) }
            section("BLADES & THEMES", Brand.mango, "Every point you score also earns a coin. Spend coins on new blades and background themes.")
        }
    }

    private func section(_ title: String, _ color: Color, _ text: String) -> some View {
        Card(accent: color) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(Brand.display(18)).foregroundColor(color)
                Text(text).font(.subheadline.weight(.semibold)).foregroundColor(Brand.cream).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Privacy policy

struct PrivacyPolicyView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScreenScaffold(title: "Privacy Policy", showsBanner: false) {
            Card {
                Text(PrivacyText.body)
                    .font(.callout)
                    .foregroundColor(Brand.cream)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button { openURL(AppLinks.privacyPolicy) } label: { Label("OPEN WEB VERSION", systemImage: "safari.fill") }
                .buttonStyle(ArcadeButtonStyle())
        }
    }
}

enum PrivacyText {
    static let body = """
    FruitSlasher is a free arcade game. This policy explains what data the app handles.

    WHAT THE APP STORES
    Your scores, coins, unlocked blades and themes, achievements and settings are saved only on your device. There is no account or login, and we never ask for your name, email, contacts, photos or location.

    GAME CENTER (OPTIONAL)
    If you are signed in to Game Center, your scores and achievements are sent to Apple's Game Center under Apple's privacy policy.

    ADVERTISING
    The app shows ads from Google AdMob. Google may collect your device's advertising identifier (only if you allow tracking), IP address and approximate location, device information and ad interactions to show, measure and protect ads. If you don't allow tracking, ads are not personalised with your advertising identifier.
    • Where required (for example in the EEA, UK and Switzerland), we ask for your consent with Google's consent message. You can change your choice any time in Settings → Ad privacy choices.
    • You can change tracking permission in iOS Settings → Privacy & Security → Tracking.
    Google's policy: https://policies.google.com/technologies/partner-sites

    META (FACEBOOK)
    Some ads may come from Meta Audience Network through AdMob. The app also uses Meta's SDK to measure our ads on Facebook and Instagram: after you answer the consent and tracking prompts, it sends app installs and launches, finished games and scores, levels cleared, achievements, coins spent on blades or themes and ad impressions, with device and app information. Your advertising identifier is included only if you allow tracking.
    Meta's policy: https://www.facebook.com/privacy/policy

    CHILDREN
    The game is not directed at children under 13 and we do not knowingly collect their personal information.

    SALE OF DATA
    We do not sell personal information.

    CONTACT
    Questions? Contact the developer through the App Store listing.
    """
}
