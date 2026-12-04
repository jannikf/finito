import SwiftUI
import UIKit

/// Swipe a task left to delete it: the same on the Up Next card and on every other task.
/// As the task slides, a red balloon inflates on the right, straining and wobbling as it
/// fills; far enough and it pops, and the task is deleted there and then (the Undo slip
/// brings it back). Let go before that and the balloon shrinks away and the task slides
/// back. Only the task moves: its row's background (Gazza's legs, under the Up Next card)
/// and the ruled lines stay on the page.
struct SwipeToDelete<Content: View>: View {
    var enabled: Bool
    /// The tall Up Next card: a bigger balloon.
    var card = false
    let onDelete: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @State private var offset: CGFloat = 0
    @State private var width: CGFloat = 350
    @State private var shattered = false

    /// How far the task must go for the balloon to pop.
    private var breakAt: CGFloat { width * 0.55 }
    private var progress: CGFloat { min(1, max(0, -offset / breakAt)) }

    var body: some View {
        ZStack(alignment: .trailing) {
            if offset < -1 || shattered {
                Balloon(progress: progress, popped: shattered)
                    .frame(width: card ? 42 : 32, height: card ? 60 : 46)
                    // Inflating well past the row's height, up over the page.
                    .scaleEffect(shattered ? 1.9 : 0.25 + 1.45 * progress, anchor: .bottom)
                    .padding(.trailing, card ? 14 : 8)
                    .accessibilityHidden(true)
            }
            content()
                .offset(x: offset)
        }
        .background {
            HorizontalCardPan(enabled: enabled && !shattered, onPan: pan)
                .allowsHitTesting(false)
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width = $0 }
        .onChange(of: enabled) { _, active in if !active && !shattered { settle() } }
        .onAppear { offset = 0; shattered = false }
    }

    private func settle() {
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85)) { offset = 0 }
    }

    /// The balloon pops: the task flies out and is deleted.
    private func shatter() {
        guard !shattered else { return }
        shattered = true
        if hapticsOn { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
        withAnimation(reduceMotion ? nil : .easeIn(duration: 0.18)) { offset = -width - 40 }
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.05 : 0.32)) { onDelete() }
    }

    private func pan(_ phase: HorizontalCardPan.Phase, _ translation: CGFloat, _ velocity: CGFloat) {
        guard !shattered else { return }
        switch phase {
        case .began:
            break
        case .changed:
            offset = min(0, max(-width, translation))
            if enabled && -offset >= breakAt { shatter() }
        case .ended:
            // A quick flick past a third of the way pops it too.
            if enabled && velocity < -900 && -offset > width * 0.3 { shatter() } else { settle() }
        case .cancelled:
            settle()
        }
    }
}

/// A sketched red balloon on a string: it inflates as `progress` grows, stretches and wobbles
/// near the end, and once `popped` it bursts into a "pop!", a ring of strokes and rubber scraps.
private struct Balloon: View {
    var progress: CGFloat
    var popped: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var burst = false

    /// Strained and quivering near bursting point.
    private var wobble: Double {
        guard progress > 0.6, !reduceMotion else { return 0 }
        return sin(Double(progress) * 60) * 4 * Double(progress)
    }

    var body: some View {
        ZStack {
            balloon
                .scaleEffect(x: 1 - 0.04 * strain, y: 1 + 0.06 * strain, anchor: .bottom)
                .rotationEffect(.degrees(wobble), anchor: .bottom)
                .opacity(popped ? 0 : 1)
            pop
        }
        .onChange(of: popped) { _, now in
            guard now else { burst = false; return }
            withAnimation(reduceMotion ? .linear(duration: 0.2) : .easeOut(duration: 0.34)) { burst = true }
        }
    }

    private var strain: CGFloat { min(1, max(0, (progress - 0.75) / 0.25)) }

    private var balloon: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            // The body: a rounded egg, a touch narrower at the bottom.
            let top = CGPoint(x: 0.5 * w, y: 0.03 * h), bottom = CGPoint(x: 0.5 * w, y: 0.7 * h)
            var body = Path()
            body.move(to: top)
            body.addCurve(to: bottom, control1: CGPoint(x: 1.08 * w, y: 0.02 * h),
                          control2: CGPoint(x: 0.82 * w, y: 0.6 * h))
            body.addCurve(to: top, control1: CGPoint(x: 0.18 * w, y: 0.6 * h),
                          control2: CGPoint(x: -0.08 * w, y: 0.02 * h))
            body.closeSubpath()
            ctx.fill(body, with: .color(Theme.pomodoro.opacity(0.92)))
            // A shine, which stretches thinner as the rubber does.
            var shine = Path()
            shine.move(to: CGPoint(x: 0.3 * w, y: 0.16 * h))
            shine.addQuadCurve(to: CGPoint(x: 0.24 * w, y: 0.36 * h), control: CGPoint(x: 0.2 * w, y: 0.22 * h))
            ctx.stroke(shine, with: .color(Theme.ivory.opacity(0.85 - 0.3 * strain)),
                       style: StrokeStyle(lineWidth: 2.2 - strain, lineCap: .round))
            ctx.stroke(body, with: .color(Theme.ink), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
            // The knot and a wavy string.
            var knot = Path()
            knot.move(to: CGPoint(x: 0.44 * w, y: 0.76 * h))
            knot.addLine(to: CGPoint(x: 0.5 * w, y: 0.7 * h))
            knot.addLine(to: CGPoint(x: 0.56 * w, y: 0.76 * h))
            knot.closeSubpath()
            ctx.fill(knot, with: .color(Theme.pomodoro))
            ctx.stroke(knot, with: .color(Theme.ink), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
            var string = Path()
            string.move(to: CGPoint(x: 0.5 * w, y: 0.76 * h))
            string.addCurve(to: CGPoint(x: 0.5 * w, y: h), control1: CGPoint(x: 0.66 * w, y: 0.84 * h),
                            control2: CGPoint(x: 0.34 * w, y: 0.92 * h))
            ctx.stroke(string, with: .color(Theme.ink.opacity(0.8)), style: StrokeStyle(lineWidth: 1, lineCap: .round))
        }
    }

    /// The burst: a "pop!", strokes flying out, and red scraps of rubber.
    private var pop: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { i in
                let angle = Double(i) * 45 + 22
                Capsule()
                    .fill(Theme.ink.opacity(0.8))
                    .frame(width: burst ? 9 : 3, height: 1.6)
                    .offset(x: burst ? 22 : 8)
                    .rotationEffect(.degrees(angle))
            }
            ForEach(0..<7, id: \.self) { i in
                let angle = Double(i) * 51 + Double((i * 19) % 13)
                let reach = CGFloat(18 + (i * 13) % 17)
                Scrap(seed: i)
                    .fill(Theme.pomodoro.opacity(0.92))
                    .frame(width: 7, height: 6)
                    .rotationEffect(.degrees(burst ? angle * 2 : 0))
                    .offset(x: burst ? cos(angle * .pi / 180) * reach : 0,
                            y: burst ? sin(angle * .pi / 180) * reach + 6 : -6)
            }
            Text("pop!")
                .font(Theme.hand(burst ? 17 : 11))
                .foregroundStyle(Theme.ink)
                .offset(x: -6, y: -8)
        }
        .offset(y: -6)
        .opacity(popped ? (burst ? 0 : 1) : 0)
        .animation(reduceMotion ? nil : .easeIn(duration: 0.2).delay(0.14), value: burst)
    }
}

/// A scrap of burst rubber: a small, crinkled blob.
private struct Scrap: Shape {
    var seed: Int
    func path(in r: CGRect) -> Path {
        var p = Path()
        let k = CGFloat(seed % 3) * 0.2
        p.move(to: CGPoint(x: r.minX, y: r.minY + k * r.height))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.minY - 2))
        p.addLine(to: CGPoint(x: r.maxX - k * r.width, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.minY + k * r.height),
                       control: CGPoint(x: r.minX, y: r.maxY + 1))
        p.closeSubpath()
        return p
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
