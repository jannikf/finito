import SwiftUI
import UIKit

/// A little theatrical delete action shared by Up Next and regular rows. The task moves;
/// Gazza's legs and the ruled lines remain on the page. A full swipe still deletes directly.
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

    private var deleteAt: CGFloat { width * 0.55 }
    private var revealWidth: CGFloat { min(card ? 88 : 72, width * 0.3) }

    private var reveal: CGFloat { min(1, max(0, -offset / revealWidth)) }

    var body: some View {
        ZStack(alignment: .trailing) {
            if offset < -1 {
                Button(action: deleteTask) {
                    ZStack {
                        Pigment(shape: Circle(), color: Theme.pomodoro)
                        PencilStroke(shape: Circle(), opacity: 0.35, width: 0.8)
                        TheatricalTrash(opening: reduceMotion ? 0 : min(1, max(0, (reveal - 0.3) / 0.7)))
                            .frame(width: 25, height: 25)
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .rotationEffect(.degrees(reduceMotion ? 0 : Double(-12 * (1 - reveal))))
                .scaleEffect(reduceMotion ? 1 : (deleting ? 0.75 : 0.88 + 0.12 * reveal))
                .padding(.trailing, card ? 14 : 8)
                .opacity(deleting ? 0 : min(1, max(0, -offset / 36)))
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
                .rotationEffect(.degrees(deleting && !reduceMotion ? -4 : 0), anchor: .leading)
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
        .onAppear { offset = 0; startingOffset = 0; deleting = false }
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
        withAnimation(reduceMotion ? nil : .easeIn(duration: 0.18)) {
            deleting = true
            offset = -width - 40
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.20)) { onDelete() }
    }

    private func pan(_ phase: HorizontalCardPan.Phase, _ translation: CGFloat, _ velocity: CGFloat) {
        guard !deleting else { return }
        switch phase {
        case .began:
            startingOffset = offset
            revealedTask = id
        case .changed:
            offset = min(0, max(-width, startingOffset + translation))
            if enabled && -offset >= deleteAt && translation <= 0 { deleteTask() }
        case .ended:
            if enabled && velocity < -900 && -offset > width * 0.3 {
                deleteTask()
            } else {
                settle(to: offset + velocity * 0.1 < -revealWidth * 0.45 ? -revealWidth : 0)
            }
        case .cancelled:
            settle(to: startingOffset)
        }
    }
}

/// The same pencil outline as SketchGlyph.trash, split at the lid so the swipe
/// opens it like a tiny stage prop. Motion follows the finger and reverses on cancel.
private struct TheatricalTrash: View {
    var opening: CGFloat

    var body: some View {
        ZStack {
            Canvas { context, size in
                var body = Path()
                for points: [(CGFloat, CGFloat)] in [
                    [(0.23, 0.29), (0.29, 0.90), (0.71, 0.87), (0.78, 0.28)],
                    [(0.42, 0.39), (0.43, 0.72)],
                    [(0.59, 0.39), (0.58, 0.72)]
                ] {
                    body.addLines(points.map { CGPoint(x: $0.0 * size.width, y: $0.1 * size.height) })
                }
                context.stroke(body, with: .color(Theme.ivory), style: StrokeStyle(lineWidth: 1.65, lineCap: .round, lineJoin: .round))
            }
            Canvas { context, size in
                var lid = Path()
                for points: [(CGFloat, CGFloat)] in [
                    [(0.15, 0.26), (0.86, 0.25)],
                    [(0.36, 0.23), (0.41, 0.11), (0.61, 0.12), (0.66, 0.23)]
                ] {
                    lid.addLines(points.map { CGPoint(x: $0.0 * size.width, y: $0.1 * size.height) })
                }
                context.stroke(lid, with: .color(Theme.ivory), style: StrokeStyle(lineWidth: 1.65, lineCap: .round, lineJoin: .round))
            }
            .rotationEffect(.degrees(Double(opening) * -32), anchor: UnitPoint(x: 0.15, y: 0.26))
            .offset(y: -2 * opening)
        }
        .accessibilityHidden(true)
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
