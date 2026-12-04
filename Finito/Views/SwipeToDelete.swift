import SwiftUI
import UIKit

/// A little theatrical delete action shared by Up Next and regular rows. The task moves;
/// Gazza's legs and the ruled lines remain on the page. A long left pull deletes on release.
struct SwipeToDelete<Content: View>: View {
    let id: UUID
    @Binding var revealedTask: UUID?
    var enabled: Bool
    var card = false
    let onDelete: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @State private var offset: CGFloat = 0
    @State private var startingOffset: CGFloat = 0
    @State private var width: CGFloat = 350
    @State private var deleting = false
    @State private var deleteFinished = false

    private var deleteAt: CGFloat { width * 0.55 }
    private var revealWidth: CGFloat { min(card ? 88 : 72, width * 0.3) }

    private var reveal: CGFloat { min(1, max(0, -offset / revealWidth)) }

    var body: some View {
        ZStack(alignment: .trailing) {
            if offset < -1 || deleting {
                Button(action: deleteTask) {
                    ZStack {
                        Pigment(shape: Circle(), color: Theme.pomodoro)
                        Circle()
                            .strokeBorder(Theme.ivory.opacity(0.18), lineWidth: 0.75)
                        Image(systemName: "trash.fill")
                            .font(.system(size: card ? 21 : 18, weight: .regular))
                            .foregroundStyle(Theme.ivory)
                            .offset(y: -0.5)
                            .accessibilityHidden(true)
                    }
                    .overlay {
                        if !reduceMotion {
                            PaperToBin(progress: deleting ? 1 : min(1, max(0, (-offset - 24) / (deleteAt - 24))),
                                       size: card ? 9 : 7)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(width: card ? 44 : 36, height: card ? 44 : 36)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .scaleEffect(reduceMotion ? 1 : (deleteFinished ? 0.82 : deleting ? 1.10 : 0.88 + 0.12 * reveal))
                .padding(.trailing, card ? 14 : 8)
                .opacity(deleteFinished ? 0 : deleting ? 1 : min(1, max(0, -offset / 36)))
                .allowsHitTesting(enabled && !deleting && offset < -36)
                .accessibilityHidden(deleting || offset >= -36)
                .accessibilityLabel("Delete task")
                .accessibilityIdentifier("swipeDeleteButton")
            }
            content()
                .overlay {
                    if offset < -1 && !deleting {
                        Color.clear.contentShape(Rectangle())
                            .onTapGesture { settle(to: 0) }
                            .accessibilityHidden(true)
                    }
                }
                .rotationEffect(.degrees(deleting && !reduceMotion ? 5 : 0), anchor: .leading)
                .offset(x: offset, y: deleting && !reduceMotion ? -8 : 0)
        }
        .background {
            HorizontalCardPan(enabled: enabled && !deleting, isOpen: offset < -1, onPan: pan)
                .allowsHitTesting(false)
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width = $0 }
        .onChange(of: enabled) { _, active in if !active && !deleting { settle(to: 0) } }
        .onChange(of: revealedTask) { _, active in
            if active != id && !deleting && offset != 0 { settle(to: 0) }
        }
        .onAppear { offset = 0; startingOffset = 0; deleting = false; deleteFinished = false }
    }

    private func settle(to value: CGFloat) {
        if value == 0 {
            if revealedTask == id { revealedTask = nil }
        } else {
            revealedTask = id
        }
        withAnimation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.85)) {
            offset = value
        }
    }

    private func deleteTask() {
        guard enabled && !deleting else { return }
        if revealedTask == id { revealedTask = nil }
        if hapticsOn { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        withAnimation(reduceMotion ? nil : .spring(duration: 0.32, bounce: 0.08)) {
            deleting = true
            offset = width + 60
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.14)) {
            withAnimation(reduceMotion ? nil : .easeIn(duration: 0.10)) { deleteFinished = true }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.34)) { onDelete() }
    }

    private func pan(_ phase: HorizontalCardPan.Phase, _ translation: CGFloat, _ velocity: CGFloat) {
        guard !deleting else { return }
        switch phase {
        case .began:
            startingOffset = offset
            revealedTask = id
        case .changed:
            offset = min(0, max(-width, startingOffset + translation))
        case .ended:
            if enabled && (-offset >= deleteAt || (velocity < -900 && -offset > width * 0.3)) {
                deleteTask()
            } else {
                settle(to: offset + velocity * 0.1 < -revealWidth * 0.45 ? -revealWidth : 0)
            }
        case .cancelled:
            settle(to: startingOffset)
        }
    }
}

/// A small piece of the notebook follows the finger into the bin. Interpolating
/// progress keeps the curved flight continuous on release, full swipe and cancellation.
nonisolated private struct PaperToBin: View, Animatable {
    var progress: CGFloat
    var size: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let t = min(1, max(0, progress))
        RoundedRectangle(cornerRadius: 1.2)
            .fill(Theme.ivory)
            .overlay {
                RoundedRectangle(cornerRadius: 1.2)
                    .strokeBorder(Theme.ink.opacity(0.25), lineWidth: 0.5)
            }
            .overlay {
                VStack(spacing: 2) {
                    Rectangle().fill(Theme.pomodoro.opacity(0.65)).frame(height: 0.7)
                    Rectangle().fill(Theme.ink.opacity(0.3)).frame(height: 0.5)
                }
                .padding(.horizontal, 2)
            }
            .frame(width: size, height: size * 1.25)
            .rotationEffect(.degrees(Double(-35 + 215 * t)))
            .scaleEffect(1 - 0.75 * t * t)
            .offset(x: -22 * (1 - t), y: -12 - 15 * sin(.pi * t) + 10 * t)
            .opacity(Double(min(1, t * 9) * min(1, (1 - t) * 5)))
    }
}

/// Installs a horizontal-only pan on the native list cell. Vertical scrolling, taps,
/// and long-press reordering retain their own recognizers, including on iOS 17.
private struct HorizontalCardPan: UIViewRepresentable {
    enum Phase { case began, changed, ended, cancelled }
    var enabled: Bool
    var isOpen: Bool
    var onPan: (Phase, CGFloat, CGFloat) -> Void

    func makeUIView(context: Context) -> PanAnchor { PanAnchor() }
    func updateUIView(_ view: PanAnchor, context: Context) {
        view.canBegin = { enabled }
        view.isOpen = isOpen
        view.onPan = onPan
        view.installIfNeeded()
    }
    static func dismantleUIView(_ view: PanAnchor, coordinator: ()) { view.uninstall() }

    final class PanAnchor: UIView, UIGestureRecognizerDelegate {
        var canBegin: () -> Bool = { false }
        var isOpen = false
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
            return canBegin() && abs(velocity.x) > abs(velocity.y) * 1.3 && (velocity.x < 0 || isOpen)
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
