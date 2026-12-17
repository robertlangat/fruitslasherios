# FruitSlasher (iOS)

A native Swift arcade game for iPhone and iPad: swipe to slice fruit, chain combos, and avoid the bombs.
It is built with **SwiftUI** for the menus and **SpriteKit** for gameplay. It plays fully offline and is free with AdMob ads.

| | |
|---|---|
| Bundle ID | `com.mobitech.fruitslasherios` |
| Version | 1.0.0 (build = CI run number for release builds) |
| Minimum iOS | 16.0 |
| Devices | iPhone and iPad, portrait only |
| Dependencies | Swift Package Manager: Google Mobile Ads SDK (≥ 13.0), Google User Messaging Platform (≥ 3.0) |
| Project | Generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen) |

![Sprites](docs/sprites_preview.jpg)

## Features
- **4 modes**
  - **Classic**: 3 lives. A missed fruit costs a life; a bomb ends the game.
  - **Time Attack**: 60 s. A bomb costs 5 s, the clock fruit adds 10 s, and there are warning effects in the last 10 s.
  - **Pipeline**: 30 levels in 3 stages (Orchard, Market, Storm), with formations, pass targets, 1 to 3 stars and unlocks.
  - **One Shot**: 1 life.
- **17 fruits**, each with its own halves and juice colour, plus bombs with lit fuses.
- **Power-ups**: Golden (+50), Frozen (5 s slow motion), Double Points (10 s), Frenzy, Extra Life (Classic), Time Bonus (+10 s, Time mode) and Shield (blocks one bomb, stacks to 3).
- **Scoring per swipe**: 1→1, 2→3, 3→6, 4→10, 5→15, 6+→25 and up. Golden is 50; a fast, centred slice is a Critical (+10). Combo callouts run AMAZING / PERFECT / INCREDIBLE / SUPER COMBO / UNSTOPPABLE / FRUIT MASTER.
- **10 blades** and **8 themes**, unlocked with coins (1 coin per point scored).
- **Game Center**: 4 leaderboards and 10 achievements, also tracked locally.
- **Screens**: splash, main menu (Play, Modes, High Scores, Blades, Themes, Achievements, Settings, How to Play, Rate Us, Share, Privacy), pause menu, and results with Share Score.
- **Settings**: music, sound effects, haptics, screen shake, ad privacy choices and reset progress.
- **Ads**: an adaptive banner on menu screens only, and an interstitial every 3 games with at least 120 s between ads. UMP consent comes first, then the ATT prompt. Debug builds always use Google test ads. Details are in [docs/APP_STORE.md](docs/APP_STORE.md#4-admob-setup).

## Project layout
```
FruitSlasher/
  App/            App entry point and AppDelegate (audio and texture preload, portrait lock)
  Game/           GameScene (rendering, input, effects), GameEngine (rules), ScoreManager,
                  PowerUpManager, PhysicsManager (ballistics and blade hit tests), nodes and pools
  GameModes/      Classic, Time, Pipeline (levels and formations), One Shot, shared wave rules
  Models/         Game enums (modes, fruits, power-ups, blades, themes), PlayerProgress, achievements
  ViewModels/     AppState (navigation, persistence, results), GameSession (scene ↔ HUD bridge)
  Views/          SwiftUI screens and components
  Ads/            AdConfiguration, InterstitialPolicy (pure rules), AdMob, interstitial, consent and banner
  Audio/          AudioManager (pooled SFX, music, interruptions), haptics
  Services/       Game Center, share and rate links
  Resources/      Assets.xcassets, Sprites.atlas, Sounds (m4a), Fonts (Archivo Black, OFL)
  PrivacyInfo.xcprivacy
FruitSlasherTests/    33 unit tests (scoring, lives, game over, power-ups, ad frequency, physics, progress)
FruitSlasherUITests/  Launch → play → pause → menu; mode selection; App Store screenshot capture
tools/generate_assets.py  Regenerates every sprite, background, icon and sound
.github/workflows/    ios.yml (build and test), release.yml (signed IPA / TestFlight), screenshots.yml
```

Gameplay logic (`GameEngine`, the managers, the mode rules and `InterstitialPolicy`) does not depend on SpriteKit or the ads SDK, so it is unit-tested deterministically with a seeded random generator.

## Building locally (Mac)
Requirements: Xcode 16 or newer (CI uses the newest stable Xcode on `macos-latest`), plus Homebrew.
```bash
brew install xcodegen
xcodegen generate          # creates FruitSlasher.xcodeproj (not committed)
open FruitSlasher.xcodeproj
```
Choose the **FruitSlasher** scheme and an iPhone or iPad simulator, then press Run. The first build resolves the Google packages through Swift Package Manager.
To run on your own device, select your team under *Signing & Capabilities*. Game Center needs the capability on your App ID.

Command line:
```bash
xcodebuild test -project FruitSlasher.xcodeproj -scheme FruitSlasher \
  -destination 'platform=iOS Simulator,name=iPhone 16' CODE_SIGNING_ALLOWED=NO
```

## CI
| Workflow | Trigger | What it does |
|---|---|---|
| **iOS build and test** | push, PR, manual | Generates the project, runs all unit and UI tests on the newest iPhone simulator, then builds an unsigned Release build for devices |
| **Signed IPA / TestFlight** | manual | Imports the signing secrets into a temporary keychain, archives, exports `FruitSlasher.ipa` (artifact) and optionally uploads it to TestFlight |
| **App Store screenshots** | manual | Captures screenshots of the real app on 6.9" iPhone and 13" iPad simulators and publishes them to the `app-store-screenshots` release |

### Verified results
These were executed in GitHub Actions (macOS runner, Xcode 26.6) on `main`:
- **33/33 unit tests passed** (scoring, lives and game over per mode, power-ups, ad frequency rules, physics, progress and persistence).
- **2/2 UI tests passed** on the iPhone simulator: launch → Play → pause/resume → swipes → back to the menu, and mode selection.
- **Unsigned Release device build succeeded** (`** BUILD SUCCEEDED **`).

**Not yet verified:** a signed IPA and the TestFlight upload need the Apple signing secrets, which aren't set up yet. The app also hasn't been run on a physical device, and real ads haven't been checked (AdMob serves limited ads until the app is linked to its store listing).

## Signing, IPA and TestFlight
See [docs/APP_STORE.md](docs/APP_STORE.md) for the required GitHub Secrets (`APPLE_TEAM_ID`, `APPLE_CERTIFICATE_BASE64`, `APPLE_CERTIFICATE_PASSWORD`, `APPLE_PROVISIONING_PROFILE_BASE64`, `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_PRIVATE_KEY`), the Game Center IDs, listing text, and step-by-step IPA and TestFlight instructions.
Certificates, profiles, `.p12` and `.p8` files are git-ignored and must never be committed. The workflows never publish to the App Store. Submitting for review is a manual decision.

## Privacy
[PRIVACY.md](PRIVACY.md) is the privacy policy (also shown in the app). `PrivacyInfo.xcprivacy` declares UserDefaults use (reason CA92.1) and no tracking by the app itself; the Google SDKs ship their own privacy manifests.

## Assets and credits
- All fruit, bomb, power-up, effect, background and icon art is original. `tools/generate_assets.py` draws it procedurally (Python, Pillow and NumPy).
- All sound effects and both music loops are synthesised by the same script (ffmpeg → AAC).
- Font: **Archivo Black** by Omnibus-Type, SIL Open Font License 1.1 (`FruitSlasher/Resources/Fonts/ArchivoBlack-OFL.txt`).

To regenerate the assets: `python3 tools/generate_assets.py` (needs Pillow, NumPy and ffmpeg).
