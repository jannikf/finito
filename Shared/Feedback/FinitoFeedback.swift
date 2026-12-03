import AVFoundation
#if os(iOS)
import UIKit
#endif

enum SettingsKey {
    static let sound = "soundEnabled"
    /// Which `FinishSound` plays as a finished task lands.
    static let finishSound = "finishSound"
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

/// What plays as a finished task lands at today's sun. Click is drawn in code; the rest
/// are recorded sounds bundled in Shared/Resources/Sounds (credits in docs/sound-credits.md).
enum FinishSound: String, CaseIterable, Identifiable {
    /// The original soft pencil click.
    case click
    case chime
    case pop
    case bell
    case softBell
    case songbird
    case confirm
    case pluck
    // The opera house, Gazza's home stage.
    case diva
    case tenor
    case staccato
    case aria
    case choir
    case harp
    case fanfare
    case bravo

    static let standard = FinishSound.click
    var id: String { rawValue }

    var title: String {
        switch self {
        case .click: String(localized: "Click")
        case .chime: String(localized: "Chime")
        case .pop: String(localized: "Pop")
        case .bell: String(localized: "Bell")
        case .softBell: String(localized: "Soft bell")
        case .songbird: String(localized: "Songbird")
        case .confirm: String(localized: "Confirm")
        case .pluck: String(localized: "Pluck")
        case .diva: String(localized: "Diva")
        case .tenor: String(localized: "Tenor")
        case .staccato: String(localized: "Staccato")
        case .aria: String(localized: "Aria")
        case .choir: String(localized: "Choir")
        case .harp: String(localized: "Harp")
        case .fanfare: String(localized: "Fanfare")
        case .bravo: String(localized: "Bravo")
        }
    }

    /// Sung notes and the sounds of the house, shown together under their own heading.
    var isOperatic: Bool {
        switch self {
        case .diva, .tenor, .staccato, .aria, .choir, .harp, .fanfare, .bravo: true
        default: false
        }
    }

    /// The bundled file's name, or nil for the click, which is drawn in code.
    var resource: String? {
        switch self {
        case .click: nil
        case .softBell: "softbell"
        default: rawValue
        }
    }

    /// Where the bundled sound sits in the app.
    var url: URL? {
        resource.flatMap { Bundle.main.url(forResource: $0, withExtension: "caf") }
    }

    static var chosen: FinishSound {
        UserDefaults.standard.string(forKey: SettingsKey.finishSound).flatMap(FinishSound.init) ?? .standard
    }

    /// A player for this sound, or nil if its file is missing.
    func makePlayer() -> AVAudioPlayer? {
        if self == .click { return try? AVAudioPlayer(data: FinitoFeedback.makeClickWAV()) }
        guard let url else { return nil }
        return try? AVAudioPlayer(contentsOf: url)
    }
}

/// The sound and light haptic when a finished task lands.
@MainActor
final class FinitoFeedback {
    static let shared = FinitoFeedback()

    #if os(iOS)
    private let impact = UIImpactFeedbackGenerator(style: .light)
    #endif
    /// A small pool per sound so several quick completions can overlap, made when first needed.
    private var pools: [FinishSound: [AVAudioPlayer]] = [:]
    private var nextPlayer = 0

    private init() {
        #if os(iOS)
        // Ambient: respects the silent switch and mixes with whatever is already playing.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        #endif
        _ = pool(for: FinishSound.chosen)
    }

    private func pool(for sound: FinishSound) -> [AVAudioPlayer] {
        if let pool = pools[sound] { return pool }
        let pool: [AVAudioPlayer] = (0..<3).compactMap { _ in
            let p = sound.makePlayer()
            p?.volume = 0.8
            p?.prepareToPlay()
            return p
        }
        pools[sound] = pool
        return pool
    }

    /// Plays a sound on its own, as Settings does when one is picked.
    func preview(_ sound: FinishSound) {
        play(sound)
    }

    private func play(_ sound: FinishSound) {
        let players = pool(for: sound)
        guard !players.isEmpty else { return }
        let p = players[nextPlayer % players.count]
        nextPlayer = (nextPlayer + 1) % players.count
        p.currentTime = 0
        p.play()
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
        guard sound else { return }
        play(FinishSound.chosen)
    }

    /// Synthesises a short click from a falling sine tone and a filtered-noise tap.
    nonisolated static func makeClickWAV() -> Data {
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
