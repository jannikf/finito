import SwiftUI
import UIKit

/// Swipe a task left to delete it: the same on the Up Next card and on every other task.
/// As the task slides, a glass of red grows on the right, trembles and cracks under a rising
/// high note; far enough and it shatters, and the task is deleted there and then (the Undo
/// slip brings it back). Let go before that and the glass shrinks away and the task slides
/// back. Only the task moves: its row's background (Gazza's legs, under the Up Next card)
/// and the ruled lines stay on the page.
struct SwipeToDelete<Content: View>: View {
    var enabled: Bool
    /// The tall Up Next card: a bigger glass.
    var card = false
    let onDelete: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @State private var offset: CGFloat = 0
    @State private var width: CGFloat = 350
    @State private var shattered = false

    /// How far the task must go for the glass to break.
    private var breakAt: CGFloat { width * 0.55 }
    private var progress: CGFloat { min(1, max(0, -offset / breakAt)) }

    var body: some View {
        ZStack(alignment: .trailing) {
            if offset < -1 || shattered {
                OperaGlass(progress: progress, shattered: shattered)
                    .frame(width: card ? 44 : 34, height: card ? 56 : 44)
                    .scaleEffect(shattered ? 1.15 : 0.3 + 0.8 * progress)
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

    /// The glass breaks: the task flies out and is deleted.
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
            // A quick flick past a third of the way breaks it too.
            if enabled && velocity < -900 && -offset > width * 0.3 { shatter() } else { settle() }
        case .cancelled:
            settle()
        }
    }
}

/// A sketched glass of red, as an opera singer's high note would find it: steady at first,
/// then trembling and cracking as `progress` nears 1, and in pieces once `shattered`.
private struct OperaGlass: View {
    var progress: CGFloat
    var shattered: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flown = false

    private var tremble: Double {
        guard progress > 0.55, !reduceMotion else { return 0 }
        return sin(Double(progress) * 70) * 5 * Double(progress)
    }

    var body: some View {
        ZStack {
            glass
                .rotationEffect(.degrees(tremble), anchor: .bottom)
                .opacity(shattered ? 0 : 1)
            notes
            shards
        }
        .onChange(of: shattered) { _, now in
            guard now else { flown = false; return }
            withAnimation(reduceMotion ? .linear(duration: 0.2) : .easeOut(duration: 0.3)) { flown = true }
        }
    }

    private var glass: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            var bowl = Path()
            bowl.move(to: CGPoint(x: 0.16 * w, y: 0.05 * h))
            bowl.addQuadCurve(to: CGPoint(x: 0.5 * w, y: 0.56 * h), control: CGPoint(x: 0.12 * w, y: 0.5 * h))
            bowl.addQuadCurve(to: CGPoint(x: 0.84 * w, y: 0.05 * h), control: CGPoint(x: 0.88 * w, y: 0.5 * h))
            bowl.closeSubpath()
            // The wine.
            ctx.drawLayer { layer in
                layer.clip(to: bowl)
                layer.fill(Path(CGRect(x: 0, y: 0.28 * h, width: w, height: h)),
                           with: .color(Theme.pomodoro.opacity(0.9)))
            }
            var stem = Path()
            stem.move(to: CGPoint(x: 0.5 * w, y: 0.56 * h))
            stem.addLine(to: CGPoint(x: 0.5 * w, y: 0.9 * h))
            stem.move(to: CGPoint(x: 0.26 * w, y: 0.93 * h))
            stem.addQuadCurve(to: CGPoint(x: 0.74 * w, y: 0.93 * h), control: CGPoint(x: 0.5 * w, y: 0.87 * h))
            ctx.stroke(bowl, with: .color(Theme.ink), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
            ctx.stroke(stem, with: .color(Theme.ink), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            // Cracks, as the note climbs.
            let crack = min(1, max(0, (progress - 0.7) / 0.25))
            if crack > 0 {
                var c = Path()
                c.move(to: CGPoint(x: 0.64 * w, y: 0.07 * h))
                c.addLine(to: CGPoint(x: 0.56 * w, y: 0.17 * h))
                c.addLine(to: CGPoint(x: 0.62 * w, y: 0.25 * h))
                c.addLine(to: CGPoint(x: 0.53 * w, y: 0.36 * h))
                c.move(to: CGPoint(x: 0.3 * w, y: 0.09 * h))
                c.addLine(to: CGPoint(x: 0.37 * w, y: 0.19 * h))
                c.addLine(to: CGPoint(x: 0.31 * w, y: 0.27 * h))
                ctx.stroke(c, with: .color(Theme.ink.opacity(crack)), lineWidth: 1)
            }
        }
    }

    /// The high note, rising as the swipe goes on.
    private var notes: some View {
        let shown = min(1, max(0, (progress - 0.25) / 0.4))
        return ZStack {
            Text("♪").offset(x: -16, y: -10 - 8 * progress)
            Text("♫").offset(x: -24, y: 4 - 12 * progress).opacity(progress > 0.6 ? 1 : 0)
        }
        .font(Theme.hand(13))
        .foregroundStyle(Theme.faded)
        .opacity(shattered ? 0 : shown)
    }

    /// Glass and wine flying apart.
    private var shards: some View {
        ZStack {
            ForEach(0..<10, id: \.self) { i in
                let angle = Double(i) * 36 + Double((i * 23) % 17)
                let reach = CGFloat(20 + (i * 11) % 19)
                Shard(seed: i)
                    .fill(i.isMultiple(of: 2) ? Theme.pomodoro.opacity(0.9) : Theme.ink.opacity(0.75))
                    .frame(width: 6, height: 7)
                    .rotationEffect(.degrees(flown ? angle * 2 : 0))
                    .offset(x: flown ? cos(angle * .pi / 180) * reach : 0,
                            y: flown ? sin(angle * .pi / 180) * reach - (flown ? 4 : 0) : -6)
                    .opacity(shattered ? (flown ? 0 : 1) : 0)
            }
        }
    }
}

/// A splinter: a small, uneven triangle.
private struct Shard: Shape {
    var seed: Int
    func path(in r: CGRect) -> Path {
        var p = Path()
        let k = CGFloat(seed % 3) * 0.15
        p.move(to: CGPoint(x: r.minX + k * r.width, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.midY + k * r.height))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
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
