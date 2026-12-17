import SwiftUI

/// Full-screen themed background with a darkening gradient so text stays readable.
struct ThemedBackground: View {
    var theme: ThemeType
    var dim: Double = 0.35

    var body: some View {
        GeometryReader { geo in
            Image(theme.imageName)
                .resizable()
                .scaledToFill()
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
                .overlay(LinearGradient(colors: [.black.opacity(dim * 0.6), .black.opacity(dim)], startPoint: .top, endPoint: .bottom))
        }
        .ignoresSafeArea()
    }
}

/// Chunky arcade button with a pressed-down animation.
struct ArcadeButtonStyle: ButtonStyle {
    var fill: Color = Brand.cream
    var text: Color = Brand.ink
    var height: CGFloat = 58

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Brand.display(20))
            .foregroundColor(text)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(fill)
                    .shadow(color: .black.opacity(0.35), radius: 0, x: 0, y: configuration.isPressed ? 1 : 5)
            )
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Brand.ink.opacity(0.85), lineWidth: 2.5))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .offset(y: configuration.isPressed ? 3 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Dark translucent card.
struct Card<Content: View>: View {
    var accent: Color? = nil
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Brand.night.opacity(0.88)))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke((accent ?? .white.opacity(0.12)), lineWidth: accent == nil ? 1 : 2))
    }
}

/// Outlined display title.
struct TitleText: View {
    var text: String
    var size: CGFloat = 34
    var color: Color = Brand.cream

    var body: some View {
        Text(text)
            .font(Brand.display(size))
            .foregroundColor(color)
            .shadow(color: Brand.ink, radius: 0, x: 2, y: 3)
            .shadow(color: Brand.ink.opacity(0.6), radius: 4)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.6)
            .lineLimit(2)
    }
}

/// Coin balance chip.
struct CoinBadge: View {
    var coins: Int

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "circle.circle.fill").foregroundColor(Brand.gold)
            Text("\(coins)").font(Brand.display(16)).foregroundColor(Brand.cream)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Capsule().fill(Color.black.opacity(0.45)))
        .overlay(Capsule().stroke(Brand.gold.opacity(0.6), lineWidth: 1.5))
        .accessibilityLabel("\(coins) coins")
    }
}

/// Standard screen: title bar with back button, scrollable content, optional banner ad.
struct ScreenScaffold<Content: View>: View {
    @EnvironmentObject var app: AppState
    var title: String
    var showsBanner = true
    var back: AppState.Route = .menu
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            ThemedBackground(theme: app.progress.theme, dim: 0.5)
            VStack(spacing: 0) {
              VStack(spacing: 0) {
                ZStack {
                    TitleText(text: title.uppercased(), size: 26)
                        .padding(.horizontal, 70)
                    HStack {
                        Button { app.go(back) } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 20, weight: .heavy))
                                .foregroundColor(Brand.ink)
                                .frame(width: 46, height: 46)
                                .background(Circle().fill(Brand.cream))
                                .overlay(Circle().stroke(Brand.ink, lineWidth: 2))
                        }
                        .accessibilityLabel("Back")
                        Spacer()
                        CoinBadge(coins: app.progress.coins)
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.top, 8)
                .padding(.bottom, 10)
                ScrollView {
                    VStack(spacing: 14) { content }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 24)
                        .frame(maxWidth: 640)
                        .frame(maxWidth: .infinity)
                }
              }
              .padScaled()
                if showsBanner { BannerAdView() }
            }
        }
    }
}

/// Enlarges phone-sized layouts on iPad so menus fill the screen. Never wraps ad views:
/// banners are kept outside so they are shown at their real size.
struct PadScaled: ViewModifier {
    func body(content: Content) -> some View {
        GeometryReader { geo in
            let s = PadScaled.factor(geo.size)
            content
                .frame(width: geo.size.width / s, height: geo.size.height / s)
                .scaleEffect(s)
                .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    static func factor(_ size: CGSize) -> CGFloat {
        guard UIDevice.current.userInterfaceIdiom == .pad, size.width > 0, size.height > 0 else { return 1 }
        return min(1.6, max(1, min(size.width / 480, size.height / 860)))
    }
}

extension View {
    func padScaled() -> some View { modifier(PadScaled()) }
}

/// Small confetti burst for new high scores (Canvas + TimelineView, iOS 15+).
struct ConfettiView: View {
    private struct Piece {
        var x: Double, speed: Double, drift: Double, spin: Double, size: Double, hue: Double, delay: Double
    }

    private let pieces: [Piece] = (0..<90).map { _ in
        Piece(x: .random(in: 0...1), speed: .random(in: 0.15...0.35), drift: .random(in: -0.08...0.08),
              spin: .random(in: 2...8), size: .random(in: 6...12), hue: .random(in: 0...1), delay: .random(in: 0...1.2))
    }
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSince(start)
                for p in pieces {
                    let tt = t - p.delay
                    guard tt > 0 else { continue }
                    let y = -20 + tt * p.speed * size.height
                    guard y < size.height + 20 else { continue }
                    let x = (p.x + sin(tt * 2 + p.spin) * p.drift) * size.width
                    var c = ctx
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(tt * p.spin))
                    c.fill(Path(CGRect(x: -p.size / 2, y: -p.size / 4, width: p.size, height: p.size / 2)),
                           with: .color(Color(hue: p.hue, saturation: 0.85, brightness: 1)))
                }
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}
