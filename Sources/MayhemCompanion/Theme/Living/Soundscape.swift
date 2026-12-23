import AppKit
import AVFoundation

/// Plays the sounds of the look in use. Each one is made the first time it is needed and kept while the app rests on nothing.
@MainActor
@Observable
final class Soundscape {
    static let shared = Soundscape()
    static let storageKey = "prismatic.sounds.v1"

    enum Volume: Int, CaseIterable, Sendable {
        case off, quiet, normal, loud
        var title: String { ["Off", "Quiet", "Normal", "Loud"][rawValue] }
        var gain: Float { [0, 0.28, 0.6, 1][rawValue] }
    }

    var volume: Volume = (UserDefaults.standard.object(forKey: storageKey) as? Int).flatMap(Volume.init(rawValue:)) ?? .normal {
        didSet {
            UserDefaults.standard.set(volume.rawValue, forKey: Self.storageKey)
            player?.volume = volume.gain
        }
    }

    @ObservationIgnored private var made: [String: Data] = [:]
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var turn = 0

    private init() {}

    /// Only one at a time: the newest one is the one that matters.
    func play(_ sound: AppSound, skin: AppSkin = AppTheme.skin) {
        guard volume != .off, !MatchRest.shared.isActive, !Self.isSilent else { return }
        turn += 1
        let turn = turn, key = "\(skin.rawValue)\(sound.rawValue)"
        if let file = made[key] { return start(file) }
        Task {
            let file = await Task.detached(priority: .userInitiated) { SoundForge.make(sound, skin).file }.value
            made[key] = file
            // Somebody asked for another one in the meantime.
            if turn == self.turn { start(file) }
        }
    }

    /// The match-found and bench sounds must not come late.
    func prepare(_ skin: AppSkin) {
        guard volume != .off else { return }
        made = made.filter { $0.key.hasPrefix(skin.rawValue) }
        Task {
            for sound in [AppSound.found, .bench, .swap] where made["\(skin.rawValue)\(sound.rawValue)"] == nil {
                let file = await Task.detached(priority: .utility) { SoundForge.make(sound, skin).file }.value
                made["\(skin.rawValue)\(sound.rawValue)"] = file
            }
        }
    }

    func letGo() {
        made.removeAll()
        player = nil
    }

    private func start(_ file: Data) {
        player?.stop()
        player = try? AVAudioPlayer(data: file)
        player?.volume = volume.gain
        player?.play()
    }

    /// Tests and pictures make no noise.
    private static let isSilent = NSClassFromString("XCTestCase") != nil || ProcessInfo.processInfo.environment["SNAP_OUT"] != nil || ProcessInfo.processInfo.processName.contains("testing")
}
