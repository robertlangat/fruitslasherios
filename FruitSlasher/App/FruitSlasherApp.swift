import SpriteKit
import SwiftUI

@main
struct FruitSlasherApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var app = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        _ = AudioManager.shared            // configures the audio session and preloads sounds
        Sprites.preload {}                 // decode the sprite atlas off the main thread
        UIApplication.shared.isIdleTimerDisabled = false
        MetaManager.shared.configure(application: application, launchOptions: launchOptions)
        return true
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        .portrait
    }
}
