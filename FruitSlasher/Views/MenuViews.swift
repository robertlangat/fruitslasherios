import StoreKit
import SwiftUI

// MARK: - Splash

struct SplashView: View {
    @EnvironmentObject var app: AppState
    @State private var logoIn = false
    @State private var sliced = false

    private let fruits: [FruitType] = [.watermelon, .orange, .pineapple, .kiwi, .strawberry]

    var body: some View {
        ZStack {
            ThemedBackground(theme: .tropical, dim: 0.25)
            GeometryReader { geo in
                ForEach(Array(fruits.enumerated()), id: \.offset) { i, f in
                    let x = geo.size.width * (0.15 + 0.175 * CGFloat(i))
                    Image("icon_\(f.rawValue)")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 84, height: 84)
                        .rotationEffect(.degrees(sliced ? Double(i * 90 + 180) : 0))
                        .scaleEffect(sliced ? 0.6 : 1)
                        .opacity(sliced ? 0 : 1)
                        .position(x: x, y: logoIn ? geo.size.height * (0.72 - 0.04 * CGFloat(i % 2)) : geo.size.height + 80)
                        .animation(.easeOut(duration: 0.7).delay(Double(i) * 0.08), value: logoIn)
                        .animation(.easeIn(duration: 0.5).delay(0.9 + Double(i) * 0.05), value: sliced)
                }
            }
            VStack(spacing: 22) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 420)
                    .padding(.horizontal, 24)
                    .scaleEffect(logoIn ? 1 : 0.3)
                    .opacity(logoIn ? 1 : 0)
                    .animation(.spring(response: 0.6, dampingFraction: 0.55), value: logoIn)
                Text("SWIPE · SLICE · SURVIVE")
                    .font(Brand.display(16))
                    .foregroundColor(Brand.lime)
                    .opacity(sliced ? 1 : 0)
                    .animation(.easeIn(duration: 0.4).delay(0.6), value: sliced)
            }
            .offset(y: -60)
        }
        .onAppear {
            logoIn = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { sliced = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { app.didFinishSplash() }
        }
    }
}

// MARK: - Main menu

struct MainMenuView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.requestReview) private var requestReview
    @State private var bob = false

    var body: some View {
        ZStack {
            ThemedBackground(theme: app.progress.theme, dim: 0.35)
            VStack(spacing: 0) {
              VStack(spacing: 0) {
                HStack {
                    Spacer()
                    CoinBadge(coins: app.progress.coins)
                }
                .padding(.horizontal, 18)
                .padding(.top, 6)
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        Image("Logo")
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 380)
                            .offset(y: bob ? -4 : 4)
                            .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: bob)
                            .padding(.bottom, 4)
                            .accessibilityLabel("FruitSlasher")
                        Button { app.start(app.lastMode) } label: {
                            Label("PLAY \(app.lastMode.title.uppercased())", systemImage: "play.fill")
                        }
                        .buttonStyle(ArcadeButtonStyle(fill: Brand.lime, height: 72))
                        .accessibilityIdentifier("playButton")
                        Button { app.go(.modes) } label: { Label("SELECT GAME MODE", systemImage: "square.grid.2x2.fill") }
                            .buttonStyle(ArcadeButtonStyle(fill: Brand.mango))
                            .accessibilityIdentifier("modesButton")
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            menuButton("HIGH SCORES", "trophy.fill") { app.go(.highScores) }
                            menuButton("BLADES", "wand.and.stars") { app.go(.blades) }
                            menuButton("THEMES", "photo.fill") { app.go(.themes) }
                            menuButton("ACHIEVEMENTS", "rosette") { app.go(.achievements) }
                            menuButton("SETTINGS", "gearshape.fill") { app.go(.settings) }
                            menuButton("HOW TO PLAY", "questionmark.circle.fill") { app.go(.howTo) }
                            ShareLink(item: AppLinks.shareText) {
                                Label("SHARE", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(ArcadeButtonStyle(height: 52))
                            menuButton("RATE US", "star.fill") {
                                AudioManager.shared.play(.click)
                                requestReview()
                            }
                        }
                        Button { app.go(.privacy) } label: {
                            Text("Privacy Policy").font(.footnote.weight(.semibold)).underline().foregroundColor(.white.opacity(0.8))
                        }
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 16)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
              }
              .padScaled()
                BannerAdView()
            }
        }
        .onAppear { NSLog("[Flow] MainMenu appear route=%@", "\(app.route)"); bob = true }
    }

    private func menuButton(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).font(Brand.display(14)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .buttonStyle(ArcadeButtonStyle(height: 52))
        .accessibilityIdentifier("menu_" + title.lowercased().replacingOccurrences(of: " ", with: "_"))
    }
}

// MARK: - Mode select

struct ModeSelectView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        ScreenScaffold(title: "Select Mode") {
            ForEach(GameMode.allCases) { mode in
                Button {
                    if mode == .pipeline { app.go(.pipelineLevels) } else { app.start(mode) }
                } label: {
                    Card(accent: mode.accent) {
                        HStack(spacing: 14) {
                            Image(systemName: mode.symbol)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(Brand.ink)
                                .frame(width: 58, height: 58)
                                .background(Circle().fill(mode.accent))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(mode.title.uppercased()).font(Brand.display(22)).foregroundColor(mode.accent)
                                Text(mode.tagline).font(.subheadline.weight(.semibold)).foregroundColor(Brand.cream)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("BEST \(app.progress.highScore(mode))").font(.caption.weight(.heavy)).foregroundColor(Brand.gold)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").foregroundColor(.white.opacity(0.6))
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("mode_\(mode.rawValue)")
            }
        }
    }
}

// MARK: - Pipeline levels

struct PipelineLevelsView: View {
    @EnvironmentObject var app: AppState
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 5)

    var body: some View {
        ScreenScaffold(title: "Pipeline", back: .modes) {
            Text("Slice enough of each level's fruit to clear it and unlock the next. Bombs fail the level.")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(Brand.cream)
                .multilineTextAlignment(.center)
            ForEach(1...3, id: \.self) { stage in
                Card(accent: Brand.mango) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("STAGE \(stage) · \(PipelineLevels.stageNames[stage - 1].uppercased())")
                            .font(Brand.display(16)).foregroundColor(Brand.mango)
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(((stage - 1) * 10 + 1)...(stage * 10), id: \.self) { n in levelButton(n) }
                        }
                    }
                }
            }
        }
    }

    private func levelButton(_ n: Int) -> some View {
        let unlocked = n <= app.progress.pipelineUnlocked
        let stars = app.progress.stars(level: n)
        return Button { if unlocked { app.start(.pipeline, level: n) } } label: {
            VStack(spacing: 2) {
                if unlocked {
                    Text("\(n)").font(Brand.display(18)).foregroundColor(Brand.ink)
                    HStack(spacing: 1) {
                        ForEach(0..<3, id: \.self) { i in
                            Image(systemName: i < stars ? "star.fill" : "star").font(.system(size: 8, weight: .bold))
                        }
                    }
                    .foregroundColor(Brand.ink.opacity(0.8))
                } else {
                    Image(systemName: "lock.fill").foregroundColor(.white.opacity(0.6))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(RoundedRectangle(cornerRadius: 12).fill(unlocked ? Brand.cream : Color.white.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .accessibilityLabel(unlocked ? "Level \(n), \(stars) stars" : "Level \(n), locked")
    }
}

// MARK: - High scores

struct HighScoresView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        ScreenScaffold(title: "High Scores") {
            ForEach(GameMode.allCases) { mode in
                Card(accent: mode.accent) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(mode.title.uppercased()).font(Brand.display(20)).foregroundColor(mode.accent)
                            Text("Best combo: \(app.progress.bestCombo(mode))").font(.subheadline.weight(.semibold)).foregroundColor(Brand.cream)
                        }
                        Spacer()
                        Text("\(app.progress.highScore(mode))").font(Brand.display(30)).foregroundColor(Brand.gold)
                    }
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text("LIFETIME").font(Brand.display(16)).foregroundColor(Brand.lime)
                    stat("Fruits sliced", app.progress.totalFruitsSliced)
                    stat("Games played", app.progress.gamesPlayed)
                    stat("Pipeline levels cleared", app.progress.pipelineCompleted.count)
                }
            }
            Button { GameCenterManager.shared.showDashboard(leaderboards: true) } label: {
                Label("GAME CENTER LEADERBOARDS", systemImage: "gamecontroller.fill")
            }
            .buttonStyle(ArcadeButtonStyle(fill: Brand.gold))
        }
    }

    private func stat(_ label: String, _ value: Int) -> some View {
        HStack {
            Text(label).foregroundColor(Brand.cream)
            Spacer()
            Text("\(value)").font(Brand.display(16)).foregroundColor(.white)
        }
        .font(.subheadline.weight(.semibold))
    }
}
