import AVFoundation
#if os(iOS)
import UIKit
#endif

enum SettingsKey {
    static let sound = "soundEnabled"
    static let haptics = "hapticsEnabled"
    /// Light, dark, or follow the system. See `AppAppearance`.
    static let appearance = "appearance"
    /// macOS: seconds the cursor must rest on the right edge before the panel slides in.
    static let edgeDelay = "edgeDelay"
    /// macOS: keep the panel open even when the cursor leaves it.
    static let pinned = "panelPinned"
    /// macOS: seconds the trash button must be held to remove a task.
    static let deleteHold = "deleteHoldSeconds"
    /// macOS, direct-download build: check GitHub for new versions once a day.
    static let autoUpdate = "automaticallyCheckForUpdates"
    static let lastUpdateCheck = "lastUpdateCheck"
    static let skippedUpdateVersion = "skippedUpdateVersion"
}

/// The click and light haptic when a tile lands in the tray.
@MainActor
final class FinitoFeedback {
    static let shared = FinitoFeedback()

    #if os(iOS)
    private let impact = UIImpactFeedbackGenerator(style: .light)
    #endif
    private var players: [AVAudioPlayer] = []
    private var nextPlayer = 0

    private init() {
        #if os(iOS)
        // Ambient: respects the silent switch and mixes with whatever is already playing.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        #endif
        let wav = Self.makeClickWAV()
        // A small pool so several quick completions can overlap.
        players = (0..<3).compactMap { _ in
            let p = try? AVAudioPlayer(data: wav)
            p?.volume = 0.8
            p?.prepareToPlay()
            return p
        }
    }

    func prepare() {
        #if os(iOS)
        impact.prepare()
        #endif
    }

    /// The click (and on iPhone the tap) as a tile lands, as Settings asks for.
    func landed() {
        let defaults = UserDefaults.standard
        click(sound: defaults.bool(forKey: SettingsKey.sound), haptics: defaults.bool(forKey: SettingsKey.haptics))
    }

    func click(sound: Bool, haptics: Bool) {
        #if os(iOS)
        if haptics { impact.impactOccurred(intensity: 0.75) }
        #endif
        guard sound, !players.isEmpty else { return }
        let p = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        p.currentTime = 0
        p.play()
    }

    /// Synthesises a short click from a falling sine tone and a filtered-noise tap.
    static func makeClickWAV() -> Data {
        let sampleRate = 44_100.0
        let duration = 0.085
        let count = Int(sampleRate * duration)
        var samples = [Int16]()
        samples.reserveCapacity(count)

        var phase = 0.0
        var seed: UInt32 = 0x9E37_79B9
        var lowpass = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let freq = 260 + 460 * exp(-t * 120)
            phase += 2 * .pi * freq / sampleRate
            let body = sin(phase) * exp(-t * 85)

            seed = seed &* 1_664_525 &+ 1_013_904_223
            let white = Double(seed) / Double(UInt32.max) * 2 - 1
            lowpass += 0.18 * (white - lowpass)
            let tap = lowpass * exp(-t * 260)

            let attack = min(1, t / 0.0015)
            let release = min(1, (duration - t) / 0.01)
            let s = (0.9 * body + 1.1 * tap) * attack * release * 0.7
            samples.append(Int16(max(-1, min(1, s)) * Double(Int16.max)))
        }

        var data = Data()
        func append<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
        let byteCount = UInt32(samples.count * 2)
        data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36) + byteCount)
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8)); append(UInt32(16))
        append(UInt16(1)); append(UInt16(1))                       // PCM, mono
        append(UInt32(sampleRate)); append(UInt32(sampleRate) * 2) // rate, byte rate
        append(UInt16(2)); append(UInt16(16))                      // block align, bits
        data.append(contentsOf: Array("data".utf8)); append(byteCount)
        for s in samples { append(s) }
        return data
    }
}
