import AVFoundation
#if os(iOS)
import UIKit
#endif

enum SettingsKey {
    static let sound = "soundEnabled"
    /// Which `FinishSound` plays as the last task of the list lands.
    static let finishSound = "finishSound"
    static let haptics = "hapticsEnabled"
    /// Seconds a task's circle is held to finish it; 0 finishes it on a tap.
    static let holdDuration = "holdToCompleteDuration"
    /// Light, dark, or follow the system. See `AppAppearance`.
    static let appearance = "appearance"
    /// iPhone: Up Next as a Live Activity on the Lock Screen and in the Dynamic Island.
    static let upNextLiveActivity = "upNextLiveActivity"
    /// macOS: seconds the cursor must rest on the right edge before the panel slides in.
    static let edgeDelay = "edgeDelay"
    /// macOS: keep the panel open even when the cursor leaves it.
    static let pinned = "panelPinned"
    /// macOS: which side of the screen the panel lives on. See `PanelSide`.
    static let panelSide = "panelSide"
    /// macOS: the shortcut that opens quick capture from any app. See `QuickCaptureShortcut`.
    static let quickCaptureShortcut = "quickCaptureShortcut"
    /// macOS, direct-download build: check GitHub for new versions once a day.
    static let autoUpdate = "automaticallyCheckForUpdates"
    static let lastUpdateCheck = "lastUpdateCheck"
    static let skippedUpdateVersion = "skippedUpdateVersion"
    /// The version an update replaced, kept across the restart so the new one can say so.
    static let updatedFrom = "updatedFromVersion"
    /// Hours of work a day holds: past this, Today says the estimates won't fit.
    static let dayHours = "dayHours"
    /// Read "tomorrow", "every Monday", "30m" in a typed task as its plan, repeat and estimate.
    static let understandPhrases = "understandPhrases"
    /// The on-device model may read a task's title to suggest steps for it. Off until allowed.
    static let suggestSteps = "suggestSteps"
    /// Mark a task that suits the time better than Up Next, from the clock and the calendar.
    static let suggestUpNext = "suggestUpNext"
    /// Offer a prep task for each of today's meetings, from the calendar.
    static let meetingPrep = "meetingPrep"
    /// Gazza dresses for the season, where his costumes have been drawn. On unless turned off.
    static let seasonalCostumes = "seasonalCostumes"
}

/// What plays as the last open task lands at today's sun: sounds from Gazza's opera house,
/// bundled in Shared/Resources/Sounds (credits in docs/sound-credits.md).
enum FinishSound: String, CaseIterable, Identifiable {
    case fanfare
    case tenor
    case staccato
    case harp

    static let standard = FinishSound.staccato
    var id: String { rawValue }

    var title: String {
        switch self {
        case .fanfare: String(localized: "Fanfare")
        case .tenor: String(localized: "Tenor")
        case .staccato: String(localized: "Staccato")
        case .harp: String(localized: "Harp")
        }
    }

    /// Where the bundled sound sits in the app.
    var url: URL? { Bundle.main.url(forResource: rawValue, withExtension: "caf") }

    /// The one chosen in Settings; a choice that no longer exists falls back to the standard.
    static var chosen: FinishSound {
        UserDefaults.standard.string(forKey: SettingsKey.finishSound).flatMap(FinishSound.init) ?? .standard
    }

    /// A player for this sound, or nil if its file is missing.
    func makePlayer() -> AVAudioPlayer? {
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
            p?.volume = 0.55
            p?.prepareToPlay()
            return p
        }
        pools[sound] = pool
        return pool
    }

    #if os(iOS)
    /// Puts the session back to ambient once a preview has finished.
    private var restoreAmbient: Task<Void, Never>?
    #endif

    /// Plays a sound on its own, as Settings does when one is picked. Unlike a finished task,
    /// a preview is asked for, so on iPhone it plays even with the silent switch on, then the
    /// session goes back to ambient.
    func preview(_ sound: FinishSound) {
        #if os(iOS)
        restoreAmbient?.cancel()
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        #endif
        let player = play(sound)
        #if os(iOS)
        let wait = (player?.duration ?? 0) + 0.3
        restoreAmbient = Task { @MainActor in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        }
        #else
        _ = player
        #endif
    }

    @discardableResult
    private func play(_ sound: FinishSound) -> AVAudioPlayer? {
        let players = pool(for: sound)
        guard !players.isEmpty else { return nil }
        let p = players[nextPlayer % players.count]
        nextPlayer = (nextPlayer + 1) % players.count
        p.currentTime = 0
        p.play()
        return p
    }

    func prepare() {
        #if os(iOS)
        impact.prepare()
        #endif
    }

    /// On iPhone the tap as each tile lands; the chosen sound only once the list is done,
    /// as one for every task was too much. Both as Settings asks for.
    func landed(listDone: Bool) {
        let defaults = UserDefaults.standard
        click(sound: listDone && defaults.bool(forKey: SettingsKey.sound),
              haptics: defaults.bool(forKey: SettingsKey.haptics))
    }

    func click(sound: Bool, haptics: Bool) {
        #if os(iOS)
        if haptics { impact.impactOccurred(intensity: 0.75) }
        #endif
        guard sound else { return }
        play(FinishSound.chosen)
    }
}
