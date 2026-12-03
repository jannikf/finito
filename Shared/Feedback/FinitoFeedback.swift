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

/// What plays as a finished task lands at today's sun: Gazza's world of the opera house
/// and the magpie, all made here as the app runs, no sound files.
enum FinishSound: String, CaseIterable, Identifiable {
    /// Two plucked strings from the orchestra pit, rising a fifth.
    case pizzicato
    /// A magpie's quick "chak-chak".
    case magpie
    /// The little bell that calls the audience back to their seats.
    case bell
    /// The original soft pencil click.
    case click

    static let standard = FinishSound.pizzicato
    var id: String { rawValue }

    var title: String {
        switch self {
        case .pizzicato: String(localized: "Pizzicato")
        case .magpie: String(localized: "Magpie")
        case .bell: String(localized: "Bell")
        case .click: String(localized: "Click")
        }
    }

    static var chosen: FinishSound {
        UserDefaults.standard.string(forKey: SettingsKey.finishSound).flatMap(FinishSound.init) ?? .standard
    }

    func wav() -> Data {
        switch self {
        case .click: FinitoFeedback.makeClickWAV()
        case .pizzicato: SoundSynth.wav(SoundSynth.pizzicato())
        case .magpie: SoundSynth.wav(SoundSynth.magpie())
        case .bell: SoundSynth.wav(SoundSynth.bell())
        }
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
        let wav = sound.wav()
        let pool: [AVAudioPlayer] = (0..<3).compactMap { _ in
            let p = try? AVAudioPlayer(data: wav)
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

/// The finishing sounds, drawn sample by sample.
enum SoundSynth {
    static let rate = 44_100.0

    /// A small, steady noise source, so each sound is the same every time.
    private struct Noise {
        var seed: UInt32
        mutating func next() -> Double {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Double(seed) / Double(UInt32.max) * 2 - 1
        }
    }

    /// Two plucked strings (Karplus-Strong), G then the D above, a moment apart.
    static func pizzicato() -> [Double] {
        let length = Int(rate * 0.5)
        var out = [Double](repeating: 0, count: length)
        var noise = Noise(seed: 0x1234_5678)
        for (freq, start, gain) in [(392.0, 0.0, 0.8), (587.33, 0.085, 1.0)] {
            let n = Int(rate / freq)
            // A softened burst with no drift: the finger, not a pick.
            var buffer = [Double](repeating: 0, count: n)
            var smooth = 0.0
            for i in 0..<n { smooth += 0.45 * (noise.next() - smooth); buffer[i] = smooth }
            let mean = buffer.reduce(0, +) / Double(n)
            buffer = buffer.map { $0 - mean }
            // Each pass round the string loses enough to be quiet within a third of a second,
            // as a plucked, undamped-by-bow string is.
            let loss = exp(log(0.001) / (freq * 0.32))
            let offset = Int(rate * start)
            var i = 0
            for k in offset..<length {
                let a = buffer[i % n], b = buffer[(i + 1) % n]
                let s = 0.5 * (a + b) * loss
                buffer[i % n] = s
                out[k] += s * gain
                i += 1
            }
        }
        return shaped(out, attack: 0.002, release: 0.05, peak: 0.6)
    }

    /// Two short rasping chirps, the second a shade lower.
    static func magpie() -> [Double] {
        let length = Int(rate * 0.24)
        var out = [Double](repeating: 0, count: length)
        var noise = Noise(seed: 0xBEEF_CAFE)
        for (start, top) in [(0.0, 2900.0), (0.105, 2600.0)] {
            let count = Int(rate * 0.075)
            let offset = Int(rate * start)
            var phase = 0.0, rasp = 0.0
            for i in 0..<count where offset + i < length {
                let t = Double(i) / rate
                let freq = top - 1100 * (t / 0.075)
                phase += 2 * .pi * freq / rate
                rasp += 0.12 * (noise.next() - rasp)
                let env = min(1, t / 0.003) * exp(-t * 45)
                // A buzzy tone: the call's harmonics, roughened a little.
                let tone = sin(phase) + 0.45 * sin(2 * phase) + 0.2 * sin(3 * phase)
                out[offset + i] += tone * (0.8 + 1.4 * rasp) * env
            }
        }
        return shaped(out, attack: 0.001, release: 0.02, peak: 0.42)
    }

    /// A small struck bell: a bright tap, then partials ringing away at their own pace.
    static func bell() -> [Double] {
        let length = Int(rate * 0.9)
        var out = [Double](repeating: 0, count: length)
        var noise = Noise(seed: 0x0BE1_1BE1)
        let base = 1318.5
        let partials: [(ratio: Double, gain: Double, decay: Double)] =
            [(1, 1, 4.5), (2.01, 0.28, 7), (2.76, 0.42, 9), (5.40, 0.18, 16), (8.93, 0.08, 24)]
        for k in 0..<length {
            let t = Double(k) / rate
            var s = 0.0
            for p in partials { s += sin(2 * .pi * base * p.ratio * t) * p.gain * exp(-t * p.decay) }
            s += noise.next() * 0.35 * exp(-t * 400)
            out[k] = s
        }
        return shaped(out, attack: 0.001, release: 0.1, peak: 0.45)
    }

    /// Fades the ends and scales to the given peak.
    static func shaped(_ samples: [Double], attack: Double, release: Double, peak: Double) -> [Double] {
        let n = samples.count
        var out = samples
        for i in 0..<n {
            let t = Double(i) / rate, left = Double(n - i) / rate
            out[i] *= min(1, t / attack) * min(1, left / release)
        }
        let top = out.map(abs).max() ?? 1
        guard top > 0 else { return out }
        return out.map { $0 / top * peak }
    }

    /// 16-bit mono PCM in a WAV wrapper.
    static func wav(_ samples: [Double]) -> Data {
        var data = Data()
        func append<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
        let byteCount = UInt32(samples.count * 2)
        data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36) + byteCount)
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8)); append(UInt32(16))
        append(UInt16(1)); append(UInt16(1))
        append(UInt32(rate)); append(UInt32(rate) * 2)
        append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); append(byteCount)
        for s in samples { append(Int16(max(-1, min(1, s)) * Double(Int16.max))) }
        return data
    }
}
