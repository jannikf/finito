import SwiftUI
import UIKit

/// The same growing tomato on Up Next and every regular task. Only the task moves;
/// Gazza's legs and the ruled lines stay on the page. A short swipe springs back,
/// while passing the existing threshold turns it into mush and deletes with Undo.
struct SwipeToDelete<Content: View>: View {
    var enabled: Bool
    /// The tall Up Next card gives the tomato a little more room.
    var card = false
    let onDelete: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @State private var offset: CGFloat = 0
    @State private var width: CGFloat = 350
    @State private var deleting = false
    @State private var mush: CGFloat = 0
    @State private var residueFade: CGFloat = 0
    @State private var showingTomato = false

    /// Keep the same deletion distance as the previous swipe effect.
    private var deleteAt: CGFloat { width * 0.55 }
    private var progress: CGFloat { min(1, max(0, -offset / deleteAt)) }

    var body: some View {
        ZStack(alignment: .trailing) {
            if showingTomato || deleting {
                SwipeTomato(progress: progress, mush: mush, fade: residueFade, reduceMotion: reduceMotion)
                    .frame(width: card ? 72 : 58, height: card ? 62 : 44)
                    .padding(.trailing, card ? 2 : 0)
                    .accessibilityHidden(true)
            }
            content()
                .offset(x: offset)
        }
        .background {
            HorizontalCardPan(enabled: enabled && !deleting, onPan: pan)
                .allowsHitTesting(false)
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width = $0 }
        .onChange(of: enabled) { _, active in if !active && !deleting { settle() } }
        .onAppear { offset = 0; deleting = false; mush = 0; residueFade = 0; showingTomato = false }
    }

    private func settle() {
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85)) {
            offset = 0
        } completion: {
            if offset == 0 && !deleting { showingTomato = false }
        }
    }

    /// Show the result before clearing it: crossfade, hold the mush, then fade it away.
    private func squash() {
        guard !deleting else { return }
        deleting = true
        if hapticsOn { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
        withAnimation(.easeOut(duration: 0.16)) { mush = 1 }
        withAnimation(reduceMotion ? nil : .easeIn(duration: 0.18)) { offset = -width - 40 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            withAnimation(.easeOut(duration: 0.16)) { residueFade = 1 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.56) { onDelete() }
    }

    private func pan(_ phase: HorizontalCardPan.Phase, _ translation: CGFloat, _ velocity: CGFloat) {
        guard !deleting else { return }
        switch phase {
        case .began:
            showingTomato = true
        case .changed:
            offset = min(0, max(-width, translation))
            if enabled && -offset >= deleteAt { squash() }
        case .ended:
            // Preserve the quick flick past a third of the row.
            if enabled && velocity < -900 && -offset > width * 0.3 { squash() } else { settle() }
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
