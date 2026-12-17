import SwiftUI

// MARK: - Blades

struct BladeCollectionView: View {
    @EnvironmentObject var app: AppState
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ScreenScaffold(title: "Blades") {
            Text("Earn coins by scoring points, then unlock new blades. No real money needed.")
                .font(.subheadline.weight(.semibold)).foregroundColor(Brand.cream).multilineTextAlignment(.center)
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(BladeType.allCases) { blade in bladeCard(blade) }
            }
        }
    }

    private func bladeCard(_ blade: BladeType) -> some View {
        let owned = app.progress.unlockedBlades.contains(blade.rawValue)
        let selected = app.progress.selectedBlade == blade.rawValue
        let affordable = app.progress.coins >= blade.cost
        return Button { app.select(blade: blade) } label: {
            VStack(spacing: 10) {
                BladePreview(blade: blade).frame(height: 54)
                Text(blade.title.uppercased()).font(Brand.display(13)).foregroundColor(Brand.cream).lineLimit(1).minimumScaleFactor(0.7)
                Group {
                    if selected {
                        Label("EQUIPPED", systemImage: "checkmark.circle.fill").foregroundColor(Brand.lime)
                    } else if owned {
                        Text("TAP TO EQUIP").foregroundColor(.white.opacity(0.8))
                    } else {
                        Label("\(blade.cost)", systemImage: "circle.circle.fill").foregroundColor(affordable ? Brand.gold : .white.opacity(0.5))
                    }
                }
                .font(.caption.weight(.heavy))
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 18).fill(Brand.night.opacity(0.9)))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(selected ? Brand.lime : .white.opacity(0.12), lineWidth: selected ? 3 : 1))
            .opacity(owned || affordable ? 1 : 0.75)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(blade.title), \(owned ? (selected ? "equipped" : "owned") : "\(blade.cost) coins")")
    }
}

/// Animated swoosh showing a blade's colours.
struct BladePreview: View {
    var blade: BladeType
    @State private var phase = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let path = Path { p in
                p.move(to: CGPoint(x: w * 0.08, y: h * 0.8))
                p.addQuadCurve(to: CGPoint(x: w * 0.92, y: h * 0.2), control: CGPoint(x: w * 0.45, y: h * 0.05))
            }
            ZStack {
                path.stroke(LinearGradient(colors: blade.swiftUIGradient, startPoint: phase ? .leading : .trailing, endPoint: phase ? .trailing : .leading),
                            style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .blur(radius: 6)
                    .opacity(blade == .shadow ? 0.9 : 0.8)
                path.stroke(Color(blade.core), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            }
        }
        .onAppear { withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { phase = true } }
    }
}

// MARK: - Themes

struct ThemesView: View {
    @EnvironmentObject var app: AppState
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ScreenScaffold(title: "Themes") {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(ThemeType.allCases) { theme in themeCard(theme) }
            }
        }
    }

    private func themeCard(_ theme: ThemeType) -> some View {
        let owned = app.progress.unlockedThemes.contains(theme.rawValue)
        let selected = app.progress.selectedTheme == theme.rawValue
        let affordable = app.progress.coins >= theme.cost
        return Button { app.select(theme: theme) } label: {
            VStack(spacing: 6) {
                Image(theme.imageName)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 150)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(alignment: .center) {
                        if !owned {
                            Image(systemName: "lock.fill").font(.title).foregroundColor(.white).shadow(radius: 4)
                        }
                    }
                Text(theme.title.uppercased()).font(Brand.display(12)).foregroundColor(Brand.cream).lineLimit(1).minimumScaleFactor(0.7)
                Group {
                    if selected { Label("SELECTED", systemImage: "checkmark.circle.fill").foregroundColor(Brand.lime) }
                    else if owned { Text("TAP TO USE").foregroundColor(.white.opacity(0.8)) }
                    else { Label("\(theme.cost)", systemImage: "circle.circle.fill").foregroundColor(affordable ? Brand.gold : .white.opacity(0.5)) }
                }
                .font(.caption.weight(.heavy))
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 18).fill(Brand.night.opacity(0.9)))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(selected ? Brand.lime : .white.opacity(0.12), lineWidth: selected ? 3 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(theme.title), \(owned ? (selected ? "selected" : "owned") : "\(theme.cost) coins")")
    }
}

// MARK: - Achievements

struct AchievementsView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        ScreenScaffold(title: "Achievements") {
            ForEach(Achievement.allCases) { a in
                let p = a.progress(app.progress)
                let done = app.progress.unlockedAchievements.contains(a.rawValue)
                Card(accent: done ? Brand.gold : nil) {
                    HStack(spacing: 12) {
                        Image(systemName: done ? "rosette" : "lock.circle")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundColor(done ? Brand.gold : .white.opacity(0.5))
                            .frame(width: 44)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(a.title.uppercased()).font(Brand.display(15)).foregroundColor(done ? Brand.gold : Brand.cream)
                            Text(a.detail).font(.subheadline.weight(.semibold)).foregroundColor(.white.opacity(0.85))
                            ProgressView(value: p).tint(done ? Brand.gold : Brand.lime)
                        }
                    }
                }
            }
            Button { GameCenterManager.shared.showDashboard(leaderboards: false) } label: {
                Label("OPEN IN GAME CENTER", systemImage: "gamecontroller.fill")
            }
            .buttonStyle(ArcadeButtonStyle(fill: Brand.gold))
        }
    }
}
