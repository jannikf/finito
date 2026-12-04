import SwiftUI
import UIKit

/// The note moves; its row background (Gazza's lower body) stays on the page.
/// A transparent action area avoids painting a red block over the visual reveal.
struct UpNextSwipeCard<Content: View>: View {
    var enabled: Bool
    let onRemove: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var offset: CGFloat = 0
    @State private var startingOffset: CGFloat = 0
    @State private var width: CGFloat = 350

    private var revealWidth: CGFloat { min(200, width * 0.56) }

    var body: some View {
        ZStack(alignment: .trailing) {
            if offset < -1 {
                Button(action: onRemove) {
                    VStack(spacing: 5) {
                        SketchGlyph(kind: .eraser, size: 23, color: Theme.accent)
                        Text("Remove").font(Theme.text(12, .semibold))
                    }
                    .foregroundStyle(Theme.accent)
                    .frame(width: 58, height: 64)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 2)
                .opacity(min(1, max(0, -offset / 70)))
                .allowsHitTesting(offset < -40)
                .accessibilityHidden(offset >= -40)
                .accessibilityIdentifier("removeUpNextButton")
            }

            content()
                .overlay {
                    if offset < -1 {
                        Color.clear.contentShape(Rectangle())
                            .onTapGesture { settle(to: 0) }
                            .accessibilityHidden(true)
                    }
                }
                .offset(x: offset)
        }
        .background {
            HorizontalCardPan(enabled: enabled, isOpen: offset < -1, onPan: pan)
                .allowsHitTesting(false)
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width = $0 }
        .onChange(of: enabled) { _, active in if !active { settle(to: 0) } }
    }

    private func settle(to value: CGFloat) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { offset = value }
    }

    private func pan(_ phase: HorizontalCardPan.Phase, _ translation: CGFloat, _ velocity: CGFloat) {
        switch phase {
        case .began:
            startingOffset = offset
        case .changed:
            offset = min(0, max(-width, startingOffset + translation))
        case .ended:
            guard enabled else { settle(to: 0); return }
            if offset < -width * 0.78, velocity <= 0 {
                onRemove()
            } else {
                settle(to: offset + velocity * 0.12 < -revealWidth * 0.45 ? -revealWidth : 0)
            }
        case .cancelled:
            settle(to: startingOffset)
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
            // The page swipe waits for this card's horizontal intent decision.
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
