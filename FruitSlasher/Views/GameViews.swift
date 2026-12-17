import SpriteKit
import SwiftUI

// MARK: - Gameplay

struct GameView: View {
    @EnvironmentObject var app: AppState
    @ObservedObject var session: GameSession
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            SpriteView(scene: session.scene, preferredFramesPerSecond: 60, options: [.ignoresSiblingOrder])
                .ignoresSafeArea()
                .accessibilityIdentifier("gameScene")
            hud.padScaled()
            if session.isPaused { pauseMenu }
        }
        .statusBarHidden(true)
        .onChange(of: scenePhase) { phase in
            if phase != .active { session.pause() }
        }
        .sheet(isPresented: $app.showPauseSettings) {
            SettingsView(embedded: true)
                .environmentObject(app)
                .presentationDetents([.medium, .large])
        }
    }

    private var hud: some View {
        VStack(spacing: 6) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(session.score)")
                        .font(Brand.display(40))
                        .foregroundColor(Brand.cream)
                        .contentTransition(.numericText())
                        .animation(.spring(response: 0.25), value: session.score)
                        .shadow(color: Brand.ink, radius: 0, x: 2, y: 3)
                        .accessibilityIdentifier("scoreLabel")
                    Text("BEST \(max(session.best, session.score))")
                        .font(.caption.weight(.heavy))
                        .foregroundColor(.white.opacity(0.85))
                    if let info = session.pipelineInfo {
                        Text(info).font(.caption2.weight(.heavy)).foregroundColor(Brand.mango)
                    }
                }
                Spacer()
                centerStatus
                Spacer()
                Button { AudioManager.shared.play(.click); session.pause() } label: {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 20, weight: .heavy))
                        .foregroundColor(Brand.ink)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Brand.cream))
                        .overlay(Circle().stroke(Brand.ink, lineWidth: 2))
                }
                .accessibilityLabel("Pause")
                .accessibilityIdentifier("pauseButton")
            }
            HStack(spacing: 8) {
                ForEach(session.powerUps) { p in
                    HStack(spacing: 4) {
                        Image(p.type.iconAsset).resizable().frame(width: 22, height: 22)
                        if let r = p.remaining { Text(String(format: "%.0fs", ceil(r))) } else { Text("×\(p.count)") }
                    }
                    .font(.caption.weight(.heavy))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color(p.type.color).opacity(0.75)))
                }
                Spacer()
                if session.combo >= 2 {
                    Text("COMBO ×\(session.combo)")
                        .font(Brand.display(16))
                        .foregroundColor(Brand.gold)
                        .shadow(color: Brand.ink, radius: 0, x: 1, y: 2)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.25), value: session.combo)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }

    @ViewBuilder private var centerStatus: some View {
        if let t = session.timeLeft {
            Text(String(format: "%d:%02d", Int(ceil(t)) / 60, Int(ceil(t)) % 60))
                .font(Brand.display(36))
                .foregroundColor(session.finalCountdown ? Brand.danger : Brand.cream)
                .scaleEffect(session.finalCountdown ? 1.15 : 1)
                .animation(.easeInOut(duration: 0.3).repeatCount(session.finalCountdown ? 99 : 0, autoreverses: true), value: session.finalCountdown)
                .shadow(color: Brand.ink, radius: 0, x: 2, y: 3)
                .accessibilityIdentifier("timerLabel")
        } else if session.maxLives > 0 {
            HStack(spacing: 6) {
                ForEach(0..<session.maxLives, id: \.self) { i in
                    Image(systemName: i < session.lives ? "heart.fill" : "heart")
                        .font(.system(size: 24, weight: .black))
                        .foregroundColor(i < session.lives ? Brand.danger : .white.opacity(0.4))
                        .shadow(color: Brand.ink, radius: 0, x: 1, y: 2)
                }
            }
            .accessibilityLabel("\(session.lives) lives")
            .padding(.top, 8)
        }
    }

    private var pauseMenu: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 14) {
                TitleText(text: "PAUSED", size: 40)
                Button { AudioManager.shared.play(.click); session.resume() } label: { Label("RESUME", systemImage: "play.fill") }
                    .buttonStyle(ArcadeButtonStyle(fill: Brand.lime, height: 64))
                    .accessibilityIdentifier("resumeButton")
                Button { app.restartGame() } label: { Label("RESTART", systemImage: "arrow.clockwise") }
                    .buttonStyle(ArcadeButtonStyle())
                Button { AudioManager.shared.play(.click); app.showPauseSettings = true } label: { Label("SETTINGS", systemImage: "gearshape.fill") }
                    .buttonStyle(ArcadeButtonStyle())
                Button { app.quitGame() } label: { Label("MAIN MENU", systemImage: "house.fill") }
                    .buttonStyle(ArcadeButtonStyle())
                    .accessibilityIdentifier("mainMenuButton")
            }
            .padding(24)
            .frame(maxWidth: 380)
            .background(RoundedRectangle(cornerRadius: 26).fill(Brand.night.opacity(0.96)))
            .overlay(RoundedRectangle(cornerRadius: 26).stroke(Brand.ink, lineWidth: 3))
            .padding(24)
            .padScaled()
        }
        .transition(.opacity)
    }
}

// MARK: - Game over

struct ResultsView: View {
    @EnvironmentObject var app: AppState
    let result: GameResult
    @State private var shown = 0

    var body: some View {
        ZStack {
            ThemedBackground(theme: app.progress.theme, dim: 0.55)
            if result.isNewBest || (result.pipelinePassed && result.stars == 3) { ConfettiView() }
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        TitleText(text: title, size: 38, color: titleColor)
                            .padding(.top, 16)
                        Text(result.reason).font(.subheadline.weight(.semibold)).foregroundColor(.white.opacity(0.85))
                        Text("\(result.mode.title.uppercased()) MODE").font(Brand.display(15)).foregroundColor(result.mode.accent)
                        if let level = result.pipelineLevel {
                            HStack(spacing: 6) {
                                Text("LEVEL \(level)").font(Brand.display(16)).foregroundColor(Brand.cream)
                                ForEach(0..<3, id: \.self) { i in
                                    Image(systemName: i < result.stars ? "star.fill" : "star").foregroundColor(Brand.gold)
                                }
                            }
                        }
                        Text("\(shown)")
                            .font(Brand.display(72))
                            .foregroundColor(Brand.gold)
                            .contentTransition(.numericText())
                            .shadow(color: Brand.ink, radius: 0, x: 3, y: 4)
                            .accessibilityIdentifier("finalScore")
                        if result.isNewBest {
                            Text("NEW HIGH SCORE!").font(Brand.display(22)).foregroundColor(Brand.lime)
                                .scaleEffect(shown == result.score ? 1.1 : 0.8)
                                .animation(.spring(response: 0.4, dampingFraction: 0.4).repeatForever(autoreverses: true), value: shown)
                        }
                        Card {
                            VStack(spacing: 8) {
                                row("Previous best", "\(result.previousBest)")
                                row("Fruits sliced", "\(result.fruitsSliced)")
                                row("Highest combo", result.bestCombo > 0 ? "×\(result.bestCombo)" : "-")
                                row("Coins earned", "+\(result.coinsEarned)")
                            }
                        }
                        if !result.newAchievements.isEmpty {
                            Card(accent: Brand.gold) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("ACHIEVEMENT UNLOCKED").font(Brand.display(14)).foregroundColor(Brand.gold)
                                    ForEach(result.newAchievements, id: \.self) { Text("🏅 \($0)").foregroundColor(Brand.cream).font(.subheadline.weight(.bold)) }
                                }
                            }
                        }
                        if result.pipelinePassed, let lvl = result.pipelineLevel, lvl < PipelineLevels.count {
                            Button { app.nextLevel() } label: { Label("NEXT LEVEL", systemImage: "forward.fill") }
                                .buttonStyle(ArcadeButtonStyle(fill: Brand.mango, height: 64))
                        }
                        Button { app.playAgain() } label: { Label(result.pipelineLevel != nil && !result.pipelinePassed ? "TRY AGAIN" : "PLAY AGAIN", systemImage: "arrow.clockwise") }
                            .buttonStyle(ArcadeButtonStyle(fill: Brand.lime, height: 64))
                            .accessibilityIdentifier("playAgainButton")
                        HStack(spacing: 12) {
                            ShareLink(item: "I scored \(result.score) in FruitSlasher \(result.mode.title) mode! 🍉🔪 \(AppLinks.shareText)") {
                                Label("SHARE", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(ArcadeButtonStyle())
                            Button { app.leaveResults(to: .menu) } label: { Label("MENU", systemImage: "house.fill") }
                                .buttonStyle(ArcadeButtonStyle())
                                .accessibilityIdentifier("resultsMenuButton")
                        }
                    }
                    .padding(.horizontal, 22)
                    .frame(maxWidth: 520)
                    .frame(maxWidth: .infinity)
                }
                .padScaled()
                BannerAdView()
            }
        }
        .onAppear { NSLog("[Flow] ResultsView appear"); countUp() }
        .onDisappear { NSLog("[Flow] ResultsView disappear") }
    }

    private var title: String {
        if let _ = result.pipelineLevel { return result.pipelinePassed ? "LEVEL CLEAR!" : "LEVEL FAILED" }
        return result.mode == .time ? "TIME'S UP!" : "GAME OVER"
    }

    private var titleColor: Color {
        if result.pipelineLevel != nil { return result.pipelinePassed ? Brand.lime : Brand.danger }
        return result.mode == .time ? Brand.gold : Brand.danger
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundColor(Brand.cream)
            Spacer()
            Text(value).font(Brand.display(17)).foregroundColor(.white)
        }
        .font(.subheadline.weight(.semibold))
    }

    /// Animated score counter.
    private func countUp() {
        let steps = 24
        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25 + Double(i) * 0.035) {
                withAnimation(.easeOut(duration: 0.05)) { shown = result.score * i / steps }
            }
        }
    }
}

// MARK: - Root

struct RootView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        ZStack {
            Brand.night.ignoresSafeArea()
            switch app.route {
            case .splash: SplashView()
            case .menu: MainMenuView()
            case .modes: ModeSelectView()
            case .pipelineLevels: PipelineLevelsView()
            case .highScores: HighScoresView()
            case .blades: BladeCollectionView()
            case .themes: ThemesView()
            case .achievements: AchievementsView()
            case .settings: SettingsView()
            case .howTo: HowToPlayView()
            case .privacy: PrivacyPolicyView()
            case .game:
                if let s = app.session { GameView(session: s) } else { let _ = NSLog("[Flow] game route without session"); MainMenuView() }
            case .results:
                if let r = app.result { ResultsView(result: r) } else { let _ = NSLog("[Flow] results route without result"); MainMenuView() }
            }
        }
        .overlay(alignment: .bottomLeading) {
            if AppState.uiTesting {
                // Invisible navigation trace read by UI tests when a screen is missing.
                Text(app.flowLog.joined(separator: " | "))
                    .font(.system(size: 1))
                    .opacity(0.02)
                    .allowsHitTesting(false)
                    .accessibilityIdentifier("flowLog")
            }
        }
        .transition(.opacity)
        .preferredColorScheme(.dark)
    }
}
