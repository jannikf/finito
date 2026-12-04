import SwiftUI
import UIKit

/// Swipe a task left to delete it: the same on the Up Next card and on every other task.
/// The task follows the finger and fades as it goes; far enough (or a quick flick) and it
/// slides off and is deleted (the Undo slip brings it back). Let go before that and it slides
/// back. Only the task moves: its row's background (Gazza's legs, under the Up Next card)
/// and the ruled lines stay on the page.
struct SwipeToDelete<Content: View>: View {
    var enabled: Bool
    /// The tall Up Next card (kept for callers; it swipes the same way).
    var card = false
    let onDelete: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @State private var offset: CGFloat = 0
    @State private var width: CGFloat = 350
    @State private var removing = false

    /// How far the task must go to be deleted.
    private var breakAt: CGFloat { width * 0.55 }
    private var progress: CGFloat { min(1, max(0, -offset / breakAt)) }

    var body: some View {
        content()
            .offset(x: offset)
            .opacity(removing ? 0 : 1 - 0.7 * Double(progress))
            .background {
                HorizontalCardPan(enabled: enabled && !removing, onPan: pan)
                    .allowsHitTesting(false)
            }
            .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width = $0 }
            .onChange(of: enabled) { _, active in if !active && !removing { settle() } }
            .onAppear { offset = 0; removing = false }
    }

    private func settle() {
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85)) { offset = 0 }
    }

    /// Far enough: the task slides off, fading out, and is deleted.
    private func remove() {
        guard !removing else { return }
        if hapticsOn { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
            removing = true
            offset = -width - 40
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.05 : 0.32)) { onDelete() }
    }

    private func pan(_ phase: HorizontalCardPan.Phase, _ translation: CGFloat, _ velocity: CGFloat) {
        guard !removing else { return }
        switch phase {
        case .began:
            break
        case .changed:
            offset = min(0, max(-width, translation))
            if enabled && -offset >= breakAt { remove() }
        case .ended:
            // A quick flick past a third of the way deletes it too.
            if enabled && velocity < -900 && -offset > width * 0.3 { remove() } else { settle() }
        case .cancelled:
            settle()
        }
    }
}

/// Installs a horizontal-only pan on the native list cell. Vertical scrolling, taps,
/// and long-press reordering retain their own recognizers, including on iOS 17.
private struct HorizontalCardPan: UIViewRepresentable {
    enum Phase { case began, changed, ended, cancelled }
    var enabled: Bool
    var onPan: (Phase, CGFloat, CGFloat) -> Void

    func makeUIView(context: Context) -> PanAnchor { PanAnchor() }
    func updateUIView(_ view: PanAnchor, context: Context) {
        view.canBegin = { enabled }
        view.onPan = onPan
        view.installIfNeeded()
    }
    static func dismantleUIView(_ view: PanAnchor, coordinator: ()) { view.uninstall() }

    final class PanAnchor: UIView, UIGestureRecognizerDelegate {
        var canBegin: () -> Bool = { false }
        var onPan: (Phase, CGFloat, CGFloat) -> Void = { _, _, _ in }
        private weak var host: UIView?
        private lazy var pan: UIPanGestureRecognizer = {
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handle))
            pan.maximumNumberOfTouches = 1
            pan.delegate = self
            return pan
        }()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil { uninstall() } else { installIfNeeded() }
        }
        override func layoutSubviews() { super.layoutSubviews(); installIfNeeded() }

        func installIfNeeded() {
            guard window != nil else { return }
            var ancestor = superview
            while let view = ancestor {
                let content = (view as? UICollectionViewCell)?.contentView ?? (view as? UITableViewCell)?.contentView
                if let content {
                    if host !== content {
                        uninstall()
                        content.addGestureRecognizer(pan)
                        host = content
                    }
                    return
                }
                ancestor = view.superview
            }
        }
        func uninstall() { host?.removeGestureRecognizer(pan); host = nil }

        override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            let velocity = pan.velocity(in: host)
            return canBegin() && abs(velocity.x) > abs(velocity.y) * 1.3 && velocity.x < 0
        }
        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            // The page swipe waits for this task's horizontal intent decision.
            other is UIPanGestureRecognizer
        }
        @objc private func handle() {
            let translation = pan.translation(in: host).x
            let velocity = pan.velocity(in: host).x
            switch pan.state {
            case .began: onPan(.began, translation, velocity)
            case .changed: onPan(.changed, translation, velocity)
            case .ended: onPan(.ended, translation, velocity)
            case .failed, .cancelled: onPan(.cancelled, translation, velocity)
            default: break
            }
        }
    }
}
