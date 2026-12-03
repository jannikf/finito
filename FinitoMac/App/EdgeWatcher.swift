import AppKit

/// Which side of the screen the panel lives on, and so which edge reveals it.
enum PanelSide: String, CaseIterable, Identifiable {
    case left, right

    var id: String { rawValue }
    var title: String {
        switch self {
        case .left: String(localized: "Left")
        case .right: String(localized: "Right")
        }
    }

    static var current: PanelSide {
        UserDefaults.standard.string(forKey: SettingsKey.panelSide).flatMap(PanelSide.init) ?? .right
    }
}

/// Decides when the cursor has rested on a screen's outer edge long enough.
/// Pure logic (no AppKit state) so it can be unit-tested.
struct EdgeDwellDetector {
    var delay: TimeInterval
    /// How close to the edge counts as "on" it, in points.
    var edgeWidth: CGFloat = 2
    /// Ignore the very top and bottom so hot corners and the menu bar keep working.
    var cornerExclusion: CGFloat = 12
    var side: PanelSide = .right

    private var restingSince: TimeInterval?
    private var restingScreen: Int?
    /// Starts disarmed so a cursor already parked on the edge at launch doesn't open the panel.
    private var armed = false

    init(delay: TimeInterval) { self.delay = delay }

    /// Feed the current cursor position. Returns the index of the screen to show
    /// the panel on, once, when the cursor has rested there for `delay`.
    mutating func update(cursor p: CGPoint, screens: [CGRect], buttonsDown: Bool, now: TimeInterval) -> Int? {
        guard !buttonsDown, let index = edgeScreen(for: p, in: screens) else {
            restingSince = nil
            restingScreen = nil
            armed = true // left the edge: allow the next trigger
            return nil
        }
        guard armed else { return nil }
        if restingScreen != index || restingSince == nil {
            restingScreen = index
            restingSince = now
        }
        if let since = restingSince, now - since >= delay {
            armed = false
            restingSince = nil
            return index
        }
        return nil
    }

    /// Call after the panel closes so a cursor still parked on the edge must leave first.
    mutating func disarm() {
        armed = false
        restingSince = nil
    }

    /// The screen whose outer edge, on the panel's side, the cursor is on, if any.
    private func edgeScreen(for p: CGPoint, in screens: [CGRect]) -> Int? {
        for (i, f) in screens.enumerated() {
            guard p.y >= f.minY + cornerExclusion, p.y <= f.maxY - cornerExclusion else { continue }
            let onEdge = side == .right
                ? p.x >= f.maxX - edgeWidth && p.x <= f.maxX
                : p.x >= f.minX && p.x <= f.minX + edgeWidth
            guard onEdge else { continue }
            // Only a real edge: not a seam where another display continues beyond it.
            let beyond = CGPoint(x: side == .right ? f.maxX + 1 : f.minX - 1, y: p.y)
            if screens.contains(where: { $0.contains(beyond) }) { continue }
            return i
        }
        return nil
    }
}

/// Polls the cursor position (no permissions needed) and reports edge dwells.
@MainActor
final class EdgeWatcher {
    private var timer: Timer?
    private var detector: EdgeDwellDetector
    private let onTrigger: (NSScreen) -> Void
    var isPaused = false

    init(onTrigger: @escaping (NSScreen) -> Void) {
        self.onTrigger = onTrigger
        detector = EdgeDwellDetector(delay: Self.currentDelay)
    }

    static var currentDelay: TimeInterval {
        let value = UserDefaults.standard.double(forKey: SettingsKey.edgeDelay)
        return value > 0 ? value : 0.35
    }

    func start() {
        let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        // A little slack lets macOS fire it alongside other work, which saves energy.
        timer.tolerance = 0.01
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func disarm() { detector.disarm() }

    private func tick() {
        guard !isPaused else { return }
        detector.delay = Self.currentDelay
        detector.side = PanelSide.current
        let screens = NSScreen.screens
        let hit = detector.update(
            cursor: NSEvent.mouseLocation,
            screens: screens.map(\.frame),
            buttonsDown: NSEvent.pressedMouseButtons != 0,
            now: ProcessInfo.processInfo.systemUptime
        )
        if let hit, hit < screens.count { onTrigger(screens[hit]) }
    }
}
