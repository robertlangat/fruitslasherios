import AVFoundation
import UIKit

enum Sound: String, CaseIterable {
    case slice1, slice2, slice3, swipe, combo, fuse, explosion, launch, bombLaunch = "bomblaunch"
    case gameOver = "gameover", click, tick, levelClear = "levelclear", start, lifeLost = "lifelost"
    case powerUp = "powerup", coin, highScore = "highscore", freeze, critical, heartbeat, shieldBlock = "shieldblock"

    /// How many copies can overlap.
    var voices: Int {
        switch self {
        case .slice1, .slice2, .slice3: return 4
        case .launch, .swipe, .click, .coin: return 3
        default: return 2
        }
    }
}

/// Sound effects and music. Uses the "ambient" audio session so the game mixes with other
/// apps and respects the silent switch; music pauses during calls and resumes afterwards.
final class AudioManager {
    static let shared = AudioManager()

    var soundOn = true
    var musicOn = true { didSet { musicOn ? resumeMusic() : music?.pause() } }

    private var players: [Sound: [AVAudioPlayer]] = [:]
    private var next: [Sound: Int] = [:]
    private var music: AVAudioPlayer?
    private var currentTrack: String?
    private var interrupted = false

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        NotificationCenter.default.addObserver(self, selector: #selector(handleInterruption(_:)),
                                               name: AVAudioSession.interruptionNotification, object: nil)
        for s in Sound.allCases {
            guard let url = Bundle.main.url(forResource: s.rawValue, withExtension: "m4a") else { continue }
            players[s] = (0..<s.voices).compactMap {
                _ in
                let p = try? AVAudioPlayer(contentsOf: url)
                p?.prepareToPlay()
                return p
            }
        }
    }

    func play(_ s: Sound, volume: Float = 1, rate: Float = 1) {
        guard soundOn, let list = players[s], !list.isEmpty else { return }
        let i = (next[s] ?? 0) % list.count
        next[s] = i + 1
        let p = list[i]
        p.enableRate = rate != 1
        p.rate = rate
        p.volume = volume
        p.currentTime = 0
        p.play()
    }

    func playSlice() { play([Sound.slice1, .slice2, .slice3].randomElement()!, volume: 0.9, rate: Float.random(in: 0.92...1.08)) }

    func playMusic(game: Bool) {
        let track = game ? "music_game" : "music_menu"
        if currentTrack != track {
            currentTrack = track
            music?.stop()
            if let url = Bundle.main.url(forResource: track, withExtension: "m4a") {
                music = try? AVAudioPlayer(contentsOf: url)
                music?.numberOfLoops = -1
                music?.volume = 0.45
                music?.prepareToPlay()
            }
        }
        resumeMusic()
    }

    func setMusicDucked(_ ducked: Bool) { music?.setVolume(ducked ? 0.18 : 0.45, fadeDuration: 0.3) }

    func resumeMusic() {
        guard musicOn, !interrupted, let m = music, !m.isPlaying else { return }
        m.play()
    }

    func pauseAll() { music?.pause() }

    @objc private func handleInterruption(_ n: Notification) {
        guard let raw = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        if type == .began {
            interrupted = true
            music?.pause()
        } else {
            interrupted = false
            try? AVAudioSession.sharedInstance().setActive(true)
            resumeMusic()
        }
    }
}

/// Haptic feedback, switchable in Settings.
final class HapticsManager {
    static let shared = HapticsManager()
    var enabled = true
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private let notify = UINotificationFeedbackGenerator()

    func impact(_ strength: Int) {
        guard enabled else { return }
        switch strength {
        case 0: light.impactOccurred()
        case 1: medium.impactOccurred()
        default: heavy.impactOccurred()
        }
    }

    func success() { if enabled { notify.notificationOccurred(.success) } }
    func failure() { if enabled { notify.notificationOccurred(.error) } }
}
