# FruitSlasher: App Store preparation

Everything needed to set up App Store Connect, build a signed IPA, and send it to TestFlight.
**Nothing here publishes the app.** Submitting for App Review is a separate manual step that only you take.

---

## 1. Listing text

| Field | Value (limits) |
|---|---|
| App name | **FruitSlasher** (30) |
| Subtitle | **Swipe, Slice & Combo Arcade** (30) |
| Category | Games → Arcade (secondary: Games → Action) |
| Age rating | 4+ (cartoon fruit only, no violence against characters). Answer "Infrequent/Mild" to nothing; ads are disclosed separately. |
| Price | Free |
| Promotional text (170) | Four ways to play, 17 juicy fruits, 10 blades to unlock and 30 Pipeline levels. Swipe fast, chain combos and dodge the bombs! |
| Keywords (100) | `fruit,slice,slicing,swipe,arcade,combo,blade,juice,cut,casual,offline,reflex,bomb,samurai,chop` |
| Support URL | Your website or the repo: https://github.com/robertlangat/fruitslasherios |
| Privacy Policy URL | https://github.com/robertlangat/fruitslasherios/blob/main/PRIVACY.md |

> Tip: avoid using other games' names (for example "Fruit Ninja") in the name, subtitle or keywords. Apple rejects listings that use trademarks they don't own.

### Description (4000)

```
Swipe your finger, slice the fruit, and chase the perfect combo!

FruitSlasher is a fast, juicy arcade game built for iPhone and iPad. Fruit flies up from the bottom of the screen. Slice it before it falls, chain several in one swipe for huge combo points, and keep away from the bombs.

FOUR WAYS TO PLAY
• Classic: three lives. Missed fruit costs a life, and a bomb ends the run.
• Time Attack: 60 seconds of nonstop slicing. Bombs cost time, and the clock fruit gives you +10 seconds.
• Pipeline: 30 handcrafted levels across three stages. Earn up to three stars on each one.
• One Shot: one life, no mistakes. How far can you go?

COMBOS AND POWER-UPS
• Slice several fruits in one swipe for AMAZING, PERFECT and INCREDIBLE combos, all the way up to FRUIT MASTER.
• Golden fruit (+50), Frozen fruit (slow motion), Double Points, Frenzy, Extra Life, Time Bonus and Shield.
• Fast, centred slices score Critical hits.

UNLOCK AND COLLECT
• 10 blades with their own trails and sparks: Fire, Ice, Lightning, Rainbow, Galaxy, Plasma and more.
• 8 backgrounds, from Tropical Beach to Neon Night and Volcano.
• 10 achievements and leaderboards for every mode with Game Center.

MADE FOR PLAYING ANYWHERE
• Plays fully offline.
• Smooth 60 fps with juicy particles, haptics and screen shake (each one can be switched off).
• Music and sound effects with separate switches.

Free to play with ads. No purchases, no accounts, no timers.
```

### What's New (version 1.0.0)
```
First release! Four game modes, 17 fruits, 10 blades, 8 themes and Game Center leaderboards.
```

---

## 2. Screenshots

The **App Store screenshots** workflow (`Actions → App Store screenshots → Run workflow`) runs the real app on the newest iPhone Pro Max (6.9") and iPad Pro 13" simulators. It uses a demo autopilot that slices real fruit, then publishes the PNGs to the `app-store-screenshots` release:
https://github.com/robertlangat/fruitslasherios/releases/tag/app-store-screenshots

The `-screenshots` launch argument switches the autopilot on. It only exists for this automated run; normal play never uses it.

Upload the `iphone_*.png` files to **iPhone 6.9" Display** and the `ipad_*.png` files to **iPad 13" Display**. App Store Connect scales them for smaller devices.

---

## 3. App Store Connect setup (one time)

1. **Certificates, IDs & Profiles → Identifiers → +** → App ID `com.mobitech.fruitslasherios`, with the **Game Center** capability ticked.
2. **App Store Connect → Apps → + New App**: platform iOS, name FruitSlasher, primary language English, bundle ID `com.mobitech.fruitslasherios`, SKU `fruitslasherios`.
3. **App Information**: category, age rating questionnaire (answer *Yes* to "contains ads"), privacy policy URL.
4. **App Privacy** (nutrition label). Data collected by the Google Mobile Ads SDK:

   | Data type | Use | Linked to user | Used for tracking |
   |---|---|---|---|
   | Identifiers → Device ID | Third-party advertising, Analytics | No | **Yes** (only when the user allows ATT) |
   | Usage Data → Advertising Data, Product Interaction | Third-party advertising, Analytics | No | Yes |
   | Diagnostics → Crash Data, Performance Data | Analytics | No | No |
   | Location → Coarse Location | Third-party advertising | No | Yes |

   Game Center data is collected by Apple, not by you, so it is not declared here. Check Google's current guidance before submitting: https://developers.google.com/admob/ios/privacy/data-disclosure

5. **Game Center** (Features → Game Center). Create these with **exactly** these IDs (the app submits to them):

   **Leaderboards** (classic, high score is best, integer):

   | Reference name | Leaderboard ID |
   |---|---|
   | Classic | `com.mobitech.fruitslasherios.leaderboard.classic` |
   | Time Attack | `com.mobitech.fruitslasherios.leaderboard.time` |
   | Pipeline | `com.mobitech.fruitslasherios.leaderboard.pipeline` |
   | One Shot | `com.mobitech.fruitslasherios.leaderboard.oneshot` |

   **Achievements** (points are a suggestion; the total must be 1000 or less):

   | Title | Achievement ID | Description | Points |
   |---|---|---|---|
   | First Cut | `com.mobitech.fruitslasherios.achievement.firstslice` | Slice your first fruit. | 10 |
   | Fruit Fan | `com.mobitech.fruitslasherios.achievement.slice100` | Slice 100 fruits. | 20 |
   | Slicer in Training | `com.mobitech.fruitslasherios.achievement.slice1000` | Slice 1,000 fruits. | 40 |
   | Orchard Destroyer | `com.mobitech.fruitslasherios.achievement.slice10000` | Slice 10,000 fruits. | 100 |
   | Combo Artist | `com.mobitech.fruitslasherios.achievement.combo5` | Slice 5 fruits in one swipe. | 30 |
   | High Scorer | `com.mobitech.fruitslasherios.achievement.score500` | Score 500 points in one game. | 30 |
   | Score Legend | `com.mobitech.fruitslasherios.achievement.score1000` | Score 1,000 points in one game. | 60 |
   | Blade Collector | `com.mobitech.fruitslasherios.achievement.allblades` | Unlock every blade. | 80 |
   | Pipeline Master | `com.mobitech.fruitslasherios.achievement.allpipeline` | Complete all Pipeline levels. | 100 |
   | Dedicated Slicer | `com.mobitech.fruitslasherios.achievement.games100` | Play 100 games. | 50 |

   Each achievement needs a 512×512 or 1024×1024 image. The `icon_*` images in `Assets.xcassets` (`FruitSlasher/Resources/Assets.xcassets`) can be enlarged for this, or use `docs/AppIcon-1024.png`.

6. After the app is live, set `AppLinks.appStoreID` in `FruitSlasher/Services/GameCenterManager.swift` to the numeric Apple ID (App Information → Apple ID). This makes **Share** link to the store page. Until then, Share sends the score text without a store link, and **Rate Us** uses Apple's in-app review prompt.

---

## 4. AdMob setup

The app uses these iOS units (production builds only; Debug builds always use Google's test units):

| | ID |
|---|---|
| App ID | `ca-app-pub-8306955081407788~2879574386` |
| Banner (adaptive) | `ca-app-pub-8306955081407788/4990878198` |
| Interstitial | `ca-app-pub-8306955081407788/4823357238` |

In the AdMob console:
1. **Apps → FruitSlasher (iOS) → App settings**: link it to the App Store listing once it is live. Ads serve at limited volume until then.
2. **Privacy & messaging → GDPR**: create and publish a consent message for this app. The in-app UMP form only appears once that message exists.
3. **Privacy & messaging → IDFA explainer** (optional): an explainer screen shown before the iOS ATT prompt.
4. **Blocking controls → Content**: set the maximum ad content rating to **G** or **PG** to match a 4+ game.
5. **app-ads.txt**: put the line AdMob shows you at `https://<your developer website>/app-ads.txt`, and use that same website as the *Marketing/Support URL* domain in App Store Connect.

Ad behaviour in the app:
- Banners appear on the main menu, mode select, Pipeline levels, high scores, settings, game over and collection screens. They never appear during gameplay and sit inside the safe area.
- An interstitial shows after every 3rd completed game, at a natural break (Play Again, Next Level or Menu on the results screen). It needs at least 120 s since the last one and is never shown in the first 120 s after launch, on pause or resume, or on top of another ad. It is preloaded in the background.
- There are no rewarded or app-open ads and no other ad networks.

---

## 5. GitHub Secrets for signing

Add these in **GitHub → repo → Settings → Secrets and variables → Actions → New repository secret**. Never commit any of these files.

| Secret | How to get it |
|---|---|
| `APPLE_TEAM_ID` | developer.apple.com → Membership → Team ID (10 characters) |
| `APPLE_CERTIFICATE_BASE64` | An **Apple Distribution** certificate exported from Keychain Access as `.p12` (include the private key), then run `base64 -i dist.p12 \| pbcopy` |
| `APPLE_CERTIFICATE_PASSWORD` | The password you chose when exporting the `.p12` |
| `APPLE_PROVISIONING_PROFILE_BASE64` | Profiles → + → **App Store Connect** distribution profile for `com.mobitech.fruitslasherios` with that certificate. Download it, then `base64 -i FruitSlasher_AppStore.mobileprovision \| pbcopy` |
| `APP_STORE_CONNECT_KEY_ID` | App Store Connect → Users and Access → Integrations → **App Store Connect API** → + (role *App Manager*), then copy the Key ID |
| `APP_STORE_CONNECT_ISSUER_ID` | The Issuer ID shown at the top of the same page |
| `APP_STORE_CONNECT_PRIVATE_KEY` | The full text of the downloaded `AuthKey_XXXX.p8`, including the BEGIN and END lines (it can be downloaded only once) |

Creating the `.p12` on a Mac: Keychain Access → Certificate Assistant → *Request a Certificate From a Certificate Authority* → save to disk. Upload that CSR at developer.apple.com → Certificates → + → **Apple Distribution**. Download and double-click the `.cer`, then in Keychain Access → *My Certificates* right-click it → **Export** → `.p12`.

---

## 6. Building a signed IPA

**From GitHub (no Mac needed):**
1. Actions → **Signed IPA / TestFlight** → Run workflow. Leave *upload_to_testflight* **off**.
2. When it finishes, download the `FruitSlasher-ipa` artifact from the run page. It holds `FruitSlasher.ipa`.

The build number is the workflow run number, so each run is accepted by App Store Connect. The version stays `1.0.0`; change `MARKETING_VERSION` in `project.yml` for the next release.

**On a Mac:**
```bash
brew install xcodegen
xcodegen generate
open FruitSlasher.xcodeproj
```
In Xcode, select the *FruitSlasher* target → Signing & Capabilities and pick your team. Choose **Any iOS Device**, then **Product → Archive**. In the Organizer, use **Distribute App → App Store Connect → Export** to get an IPA, or **Upload** to send it to TestFlight directly.

---

## 7. Uploading to TestFlight

**From GitHub:** Actions → **Signed IPA / TestFlight** → Run workflow with **upload_to_testflight = true**. The workflow uploads with `xcrun altool` and your API key. Processing in App Store Connect takes 5 to 30 minutes.

**Without the workflow:** use Apple's **Transporter** app on a Mac, drag in `FruitSlasher.ipa`, then **Deliver**.

Then in App Store Connect → TestFlight:
1. Answer the export compliance question. The app declares `ITSAppUsesNonExemptEncryption = NO`, so the build is usually cleared automatically.
2. **Internal testing**: add yourself and up to 100 team members. They install through the TestFlight app.
3. **External testing** (optional): create a group and add testers. The first build goes through a short Beta App Review.

Uploading to TestFlight does **not** publish the app. To release it, you would add the build to version 1.0.0 on the *App Store* tab and press **Submit for Review**. That step is yours alone.

---

## 8. Pre-submission checklist
- [ ] Played every mode on a real iPhone and iPad from TestFlight
- [ ] Ads: banner shows on menus, interstitial shows after the 3rd game, nothing appears during play
- [ ] Consent form appears from an EEA location (or with a VPN), and *Ad Privacy Choices* reopens it
- [ ] ATT prompt appears once, after the consent form
- [ ] Game Center: leaderboards and achievements created with the IDs above and attached to version 1.0.0
- [ ] App Privacy questionnaire completed
- [ ] Screenshots uploaded for 6.9" iPhone and 13" iPad
- [ ] Support email added to `PRIVACY.md`
