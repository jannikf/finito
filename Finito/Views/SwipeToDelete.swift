import SwiftUI
import UIKit

/// A task becomes a paper ball, pulls back, then lands in the bin. Undo plays
/// the same path backwards. The row stays in the list until the catch finishes.
struct SwipeToDelete<Content: View>: View {
    let id: UUID
    @Binding var revealedTask: UUID?
    var enabled: Bool
    var card = false
    var restoring = false
    var restoreOrigin: CGFloat = 56
    var onRestoreFinished: () -> Void = {}
    let onDelete: (CGFloat) -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @State private var offset: CGFloat = 0
    @State private var startingOffset: CGFloat = 0
    @State private var width: CGFloat = 350
    @State private var busy = false
    @State private var returning = false
    @State private var progress: CGFloat = 0
    @State private var ballOrigin: CGFloat = 56
    @State private var motionTask: Task<Void, Never>?

    private var deleteAt: CGFloat { width * 0.55 }
    private var revealWidth: CGFloat { min(card ? 88 : 72, width * 0.3) }

    var body: some View {
        ZStack(alignment: .trailing) {
            if offset < -1 || busy {
                Button(action: deleteTask) {
                    DisposalBin(progress: progress, size: card ? 44 : 36)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, card ? 14 : 8)
                .opacity(busy ? 1 : min(1, max(0, -offset / 36)))
                .allowsHitTesting(enabled && !busy && offset < -36)
                .accessibilityHidden(busy || offset >= -36)
                .accessibilityLabel("Delete task")
                .accessibilityIdentifier("swipeDeleteButton")
            }
            content()
                .overlay {
                    if offset < -1 && !busy {
                        Color.clear.contentShape(Rectangle())
                            .onTapGesture { settle(to: 0) }
                            .accessibilityHidden(true)
                    }
                }
                .modifier(PaperFold(progress: progress, swipe: offset, origin: ballOrigin))
                .allowsHitTesting(!busy)
                .accessibilityHidden(busy)
            if busy && !reduceMotion {
                DisposalBall(progress: progress, origin: ballOrigin,
                             destination: width - (card ? 36 : 30))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .zIndex(busy ? 20 : 0)
        .transition(.identity)
        .background {
            HorizontalCardPan(enabled: enabled && !busy, isOpen: offset < -1, onPan: pan)
                .allowsHitTesting(false)
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width = $0 }
        .onChange(of: enabled) { _, active in if !active && !busy { settle(to: 0) } }
        .onChange(of: revealedTask) { _, active in
            if active != id && !busy && offset != 0 { settle(to: 0) }
        }
        .onAppear {
            offset = 0; startingOffset = 0
            busy = false; progress = 0; returning = false
            if restoring { restoreTask() }
        }
        .onChange(of: restoring) { _, restored in if restored { restoreTask() } }
        .onDisappear { motionTask?.cancel() }
    }

    private func restoreTask() {
        guard !returning else { return }
        motionTask?.cancel()
        guard !reduceMotion else {
            busy = false; offset = 0; progress = 0
            onRestoreFinished()
            return
        }
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            returning = true
            busy = true
            offset = 0
            progress = 1
            ballOrigin = restoreOrigin
        }
        motionTask = Task { @MainActor in
            // Lay out the inserted row at the bin end before reversing the flight.
            try? await Task.sleep(for: .milliseconds(32))
            guard !Task.isCancelled else { return }
            withAnimation(.linear(duration: PaperDisposalTiming.duration)) { progress = 0 }
            try? await Task.sleep(for: .seconds(PaperDisposalTiming.duration))
            guard !Task.isCancelled else { return }
            busy = false
            returning = false
            onRestoreFinished()
        }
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
        guard enabled && !busy else { return }
        busy = true
        ballOrigin = max(24, 56 + offset)
        if revealedTask == id { revealedTask = nil }
        if hapticsOn { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        guard !reduceMotion else { onDelete(ballOrigin); return }
        motionTask = Task { @MainActor in
            // Mount the ball at the fold origin before advancing the shared timeline.
            // Inserting it at progress 1 would skip the entire flight.
            try? await Task.sleep(for: .milliseconds(32))
            guard !Task.isCancelled else { return }
            withAnimation(.linear(duration: PaperDisposalTiming.duration)) { progress = 1 }
            try? await Task.sleep(for: .seconds(PaperDisposalTiming.duration * 0.80))
            guard !Task.isCancelled else { return }
            if hapticsOn { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.6) }
            try? await Task.sleep(for: .seconds(PaperDisposalTiming.duration * 0.20))
            guard !Task.isCancelled else { return }
            onDelete(ballOrigin)
        }
    }

    private func pan(_ phase: HorizontalCardPan.Phase, _ translation: CGFloat, _ velocity: CGFloat) {
        guard !busy else { return }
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

/// One normalized timeline drives both directions; no separate Undo approximation.
nonisolated private enum PaperDisposalTiming {
    static let duration = 0.76

    static func ramp(_ value: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat {
        let t = min(1, max(0, (value - from) / (to - from)))
        return t * t * (3 - 2 * t)
    }
}

nonisolated private struct PaperFold: AnimatableModifier {
    var progress: CGFloat
    let swipe: CGFloat
    let origin: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let fold = PaperDisposalTiming.ramp(progress, 0, 0.26)
        content
            .scaleEffect(x: 1 - 0.98 * fold, y: 1 - 0.82 * fold, anchor: .leading)
            .rotation3DEffect(.degrees(Double(fold) * 55), axis: (x: 0, y: 1, z: 0), anchor: .leading)
            .offset(x: swipe * (1 - fold) + origin * fold)
            .opacity(1 - PaperDisposalTiming.ramp(progress, 0.17, 0.28))
    }
}

/// Keep the accepted solid icon, splitting its mask at the lid so it can catch the ball.
nonisolated private struct DisposalBin: View, Animatable {
    var progress: CGFloat
    var size: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let open = PaperDisposalTiming.ramp(progress, 0.15, 0.36)
                 * (1 - PaperDisposalTiming.ramp(progress, 0.81, 0.96))
        let catchPulse = sin(.pi * PaperDisposalTiming.ramp(progress, 0.76, 1))
        let glyphSize: CGFloat = size == 44 ? 21 : 18
        ZStack {
            Pigment(shape: Circle(), color: Theme.pomodoro)
            Circle().strokeBorder(Theme.ivory.opacity(0.18), lineWidth: 0.75)
            ZStack {
                glyph(glyphSize)
                    .mask(alignment: .bottom) { Rectangle().frame(height: glyphSize * 0.85) }
                glyph(glyphSize)
                    .mask(alignment: .top) { Rectangle().frame(height: glyphSize * 0.45) }
                    .rotationEffect(.degrees(Double(open) * -35), anchor: UnitPoint(x: 0.2, y: 0.25))
                    .offset(y: -2 * open)
            }
            .frame(width: glyphSize * 1.3, height: glyphSize * 1.3)
            .rotationEffect(.degrees(Double(-6 * open + 8 * catchPulse)))
            .scaleEffect(x: 1 + 0.07 * catchPulse, y: 1 - 0.09 * catchPulse, anchor: .bottom)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func glyph(_ size: CGFloat) -> some View {
        Image(systemName: "trash.fill")
            .font(.system(size: size, weight: .regular))
            .foregroundStyle(Theme.ivory)
            .frame(width: size * 1.3, height: size * 1.3)
            .offset(y: -0.5)
    }
}

nonisolated private struct DisposalBall: View, Animatable {
    var progress: CGFloat
    let origin: CGFloat
    let destination: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let appear = PaperDisposalTiming.ramp(progress, 0.17, 0.28)
        let pull = PaperDisposalTiming.ramp(progress, 0.28, 0.40)
        let flight = PaperDisposalTiming.ramp(progress, 0.40, 0.79)
        let sink = PaperDisposalTiming.ramp(progress, 0.79, 0.87)
        let start = max(14, origin - 12 * pull)
        let x = start + (destination - start) * flight
        let y = -sin(.pi * flight) * 52 - 8 * flight + 10 * sink
        GeometryReader { geo in
            CrumpledPaper()
                .frame(width: 15, height: 15)
                .rotationEffect(.degrees(Double(-25 * pull + 420 * flight)))
                .scaleEffect((0.55 + 0.45 * appear) * (1 - 0.55 * sink))
                .opacity(appear * (1 - sink))
                .position(x: x, y: geo.size.height / 2 + y)
        }
    }
}

private struct CrumpledPaper: View {
    var body: some View {
        Canvas { context, size in
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: x * size.width, y: y * size.height)
            }
            var outline = Path()
            outline.addLines([point(0.08, 0.3), point(0.29, 0.06), point(0.66, 0.1),
                              point(0.91, 0.32), point(0.94, 0.65), point(0.7, 0.94),
                              point(0.3, 0.89), point(0.06, 0.65)])
            outline.closeSubpath()
            context.fill(outline, with: .color(Theme.ivory))
            context.stroke(outline, with: .color(Theme.ink.opacity(0.75)), style: StrokeStyle(lineWidth: 0.8, lineJoin: .round))
            var creases = Path()
            creases.addLines([point(0.29, 0.06), point(0.43, 0.39), point(0.16, 0.59)])
            creases.move(to: point(0.43, 0.39))
            creases.addLines([point(0.76, 0.53), point(0.7, 0.94)])
            creases.move(to: point(0.76, 0.53))
            creases.addLine(to: point(0.91, 0.32))
            context.stroke(creases, with: .color(Theme.ink.opacity(0.38)), style: StrokeStyle(lineWidth: 0.65, lineCap: .round))
        }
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
