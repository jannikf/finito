import SwiftUI

/// Where the status bar runs down the right edge (the iPhone Duo), or on a wide screen, the
/// controls leave the page for a column down the right edge, gathered at its foot where the
/// thumb rests: completed, settings, trash and +.
extension TodayView {
    /// Wide enough that the list would otherwise stretch across far more than it can use.
    static let sidebarFromWidth: CGFloat = 700
    static let sidebarWidth: CGFloat = 92
    /// How far left of the status column's middle its clock and Wi-Fi sit.
    static let statusColumnNudge: CGFloat = 6
    /// Trying out: the pages run on under the status column to the screen's edge, and the
    /// column's controls sit on a pane of glass over them, rather than on the book's linen.
    static let glassColumn = true

    /// A status column always takes the controls; otherwise a wide screen gets a column of its own.
    var hasSidebar: Bool { sidebarInStatusColumn || screenWidth >= Self.sidebarFromWidth }
    /// The Duo, open or shut, keeps the status bar in a column down the right edge, with room
    /// under the clock: the controls go there, on the same line as the clock and Wi-Fi.
    var sidebarInStatusColumn: Bool { screenInsets.trailing >= 60 }

    /// The Duo opened up reads as a spread: what's done on the left, the list on the right.
    var isSpread: Bool { screenWidth >= Self.sidebarFromWidth }

    /// Where the fold is, from the page's leading edge: halfway across the whole screen,
    /// status column and all.
    var foldX: CGFloat {
        (screenWidth + screenInsets.leading + screenInsets.trailing) / 2 - screenInsets.leading
    }

    /// Opened up with the status column down the right, the cover shows as wide down the left,
    /// so the two pages are the same width either side of the fold.
    var leftCover: CGFloat { isSpread && sidebarInStatusColumn && !columnOnGlass ? screenInsets.trailing : 0 }

    /// The column's controls on glass over pages that reach the screen's edge (`glassColumn`).
    var columnOnGlass: Bool { Self.glassColumn && sidebarInStatusColumn }

    /// The fold from the left page's own leading edge: its width.
    var pageFold: CGFloat { foldX - leftCover }

    /// Everything on the list is done: Gazza takes his bow on the left page.
    var isDayCleared: Bool { store.tasks.isEmpty && !drafting && finisher.isCleared(store) }

    static let ringColumn = "columnRing"

    /// The column's circle goes to a page. It slides there in UIKit (`ColumnRing`), so this
    /// needs no animation of its own.
    func moveRing(to place: ColumnPlace) {
        guard ringPlace != place else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { ringPlace = place }
    }

    /// On the Duo's outer screen the column's buttons come down to the size of the Wi-Fi
    /// icon above them; the inner screen keeps them at their usual size.
    var sidebarSizes: (glyph: CGFloat, button: CGFloat, plus: CGFloat, spacing: CGFloat) {
        sidebarInStatusColumn && screenWidth < Self.sidebarFromWidth
            ? (glyph: 32, button: 40, plus: 40, spacing: 12)
            : (glyph: 24, button: 48, plus: 46, spacing: 18)
    }

    /// Which control's page is showing, so the column can ring it.
    enum ColumnPlace { case today, completed, history, trash, settings }

    var columnPlace: ColumnPlace {
        if showSettings { return .settings }
        if showTrash { return .trash }
        if openDay != nil || showAllDays { return .history }
        return page == .completed ? .completed : .today
    }

    /// The book's linen cover, showing past the pages under the status column. The page
    /// block lies on it and casts a soft shadow onto it.
    func columnCover() -> some View {
        Theme.cover
            .overlay { LinenWeave() }
            .overlay(alignment: .leading) {
                LinearGradient(stops: [
                    .init(color: Theme.ink.opacity(0.26), location: 0),
                    .init(color: Theme.ink.opacity(0.08), location: 0.35),
                    .init(color: Theme.ink.opacity(0), location: 1),
                ], startPoint: .leading, endPoint: .trailing)
                .frame(width: 12)
            }
            .frame(width: screenInsets.trailing)
            .frame(maxHeight: .infinity)
            // Out past the pages' edge, into the column itself, as the controls are.
            .padding(.trailing, -screenInsets.trailing)
            .ignoresSafeArea(.container, edges: .vertical)
            .ignoresSafeArea(.keyboard)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// The cover down the left edge, opened up: the column's linen, the left page's shadow on it.
    func leadingCover() -> some View {
        Theme.cover
            .overlay { LinenWeave() }
            .overlay(alignment: .trailing) {
                LinearGradient(stops: [
                    .init(color: Theme.ink.opacity(0.26), location: 0),
                    .init(color: Theme.ink.opacity(0.08), location: 0.35),
                    .init(color: Theme.ink.opacity(0), location: 1),
                ], startPoint: .trailing, endPoint: .leading)
                .frame(width: 12)
            }
            .frame(width: screenInsets.leading + leftCover)
            .frame(maxHeight: .infinity)
            .padding(.leading, -screenInsets.leading)
            .ignoresSafeArea(.container, edges: .vertical)
            .ignoresSafeArea(.keyboard)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// The controls in the status column, laid over the page's right edge.
    func statusColumnControls() -> some View {
        // The status bar sits a little left of the column's middle; so do the controls.
        sidebar(width: screenInsets.trailing - Self.statusColumnNudge * 2, ruled: false)
            .padding(.trailing, Self.statusColumnNudge * 2 - screenInsets.trailing)
    }

    /// A field has the keyboard: a task being added or renamed on Today, or added from
    /// another page.
    var typing: Bool { drafting || editingID != nil || quickAdding }

    /// `ruled` sets the column apart from the page with a pencil line, where it's a column
    /// of its own rather than the status bar's. `place` rings the control whose page is open.
    /// Each control can be pressed anywhere in its paper circle, not just on the icon.
    func sidebar(width: CGFloat = sidebarWidth, ruled: Bool = true) -> some View {
        let place = columnPlace
        let typing = self.typing
        let sizes = sidebarSizes
        return VStack(spacing: sizes.spacing) {
            Spacer(minLength: 0)
            // While typing only Done stays: the keyboard covers the foot of the column.
            Group {
                columnButton(.home, size: sizes, label: "Today") { turn(to: .today) }
                    .accessibilityAddTraits(place == .today ? .isSelected : [])
                    .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(Self.ringColumn)) }) { ringSlots[.today] = $0 }
                CompletedButton(done: finisher.doneShown(in: store), landings: finisher.landings,
                                size: sizes.glyph - 3, hitSize: sizes.button, badge: sizes.button * 0.44,
                                frame: finisher.completedFrame) {
                    turn(to: place == .completed ? .today : .completed)
                }
                .frame(width: sizes.button, height: sizes.button)
                .accessibilityAddTraits(place == .completed ? .isSelected : [])
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(Self.ringColumn)) }) { ringSlots[.completed] = $0 }
                columnButton(.settings, size: sizes, label: "Settings") {
                    turn(to: place == .settings ? placeUnderSettings : .settings)
                }
                .accessibilityAddTraits(place == .settings ? .isSelected : [])
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(Self.ringColumn)) }) { ringSlots[.settings] = $0 }
                TrashButton(count: finisher.trashShown(in: store), bounce: finisher.binLandings,
                            size: sizes.button, bare: true) {
                    turn(to: place == .trash ? (page == .completed ? .completed : .today) : .trash)
                }
                    .accessibilityAddTraits(place == .trash ? .isSelected : [])
                    .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(Self.ringColumn)) }) { ringSlots[.trash] = $0 }
                    .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { finisher.trashFrame.frame = $0 }
            }
            .opacity(typing ? 0 : 1)
            .allowsHitTesting(!typing)
            .accessibilityHidden(typing)
            .animation(.easeOut(duration: 0.15), value: typing)
            // The +'s place, with a little more room above it than between the rest. It's laid
            // over the column, so Done can rise with the keyboard while the rest stays put.
            Color.clear.frame(height: sizes.plus + screenInsets.bottom)
                .padding(.top, 10)
        }
        .coordinateSpace(.named(Self.ringColumn))
        // The circle round the open page's control, behind the controls.
        .background {
            ColumnRing(slot: ringSlots[ringPlace == .history ? .completed : ringPlace],
                       size: sizes.button, springs: !reduceMotion)
                .opacity(typing ? 0 : 1)
                .animation(.easeOut(duration: 0.15), value: typing)
        }
        // Over pages that run under the column, the controls get a pane of glass of their own.
        .background {
            if columnOnGlass {
                glassPlace(sizes) { GlassPane() }
                .opacity(typing ? 0 : 1)
                .animation(.easeOut(duration: 0.15), value: typing)
            }
        }
        .buttonStyle(.plain)
        .frame(width: width)
        .frame(maxHeight: .infinity)
        .background(alignment: .leading) {
            if ruled {
                Rectangle().fill(Theme.rule.opacity(0.7)).frame(width: 0.75)
                    .padding(.vertical, 24)
            }
        }
        // The + on every page: on Today it opens a row at the end of the list; elsewhere a
        // field over the keyboard, and the page stays where it is.
        .overlay(alignment: .bottom) {
            plusDone(roundDone: true, size: sizes.plus)
                .padding(.bottom, keyboardUp ? keyboardRise + 14 : screenInsets.bottom)
        }
        .modifier(ColumnLift(knocks: columnKnocks, still: reduceMotion))
        .animation(.snappy, value: place)
        .ignoresSafeArea(.container, edges: .vertical)
        .ignoresSafeArea(.keyboard)
    }

    /// Where the glass pane lies: from a little above Today's control to a little below the +.
    private func glassPlace(_ sizes: (glyph: CGFloat, button: CGFloat, plus: CGFloat, spacing: CGFloat),
                            @ViewBuilder _ pane: @escaping () -> some View) -> some View {
        GeometryReader { column in
            let room: CGFloat = 11
            let top = (ringSlots[.today]?.minY ?? column.size.height) - room
            let bottom = column.size.height - screenInsets.bottom + room
            pane()
                .frame(width: sizes.button + room * 2, height: max(0, bottom - top))
                .position(x: column.size.width / 2, y: (top + bottom) / 2)
        }
    }

    /// One of the column's icons, pressable anywhere in its circle.
    private func columnButton(_ kind: SketchGlyphKind, size sizes: (glyph: CGFloat, button: CGFloat, plus: CGFloat, spacing: CGFloat),
                              label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            SketchGlyph(kind: kind, size: sizes.glyph - 2)
                .frame(width: sizes.button, height: sizes.button)
                .contentShape(Circle())
        }
        .accessibilityLabel(label)
    }

    func settingsButton(size: CGFloat = 22, action: (() -> Void)? = nil) -> some View {
        Button { if let action { action() } else { showSettings = true } } label: {
            SketchGlyph(kind: .settings, size: size).frame(width: 44, height: 44)
        }
        .accessibilityLabel("Settings")
    }

    /// + while browsing; Done while typing, just above the keyboard.
    func plusDone(roundDone: Bool = false, size: CGFloat = 58) -> some View {
        PlusDoneButton(isTyping: typing, isDone: doneShown,
                       onAdd: { hasSidebar && columnPlace != .today ? startQuickAdd() : startDraft() },
                       onDone: endTyping, roundDone: roundDone, plusSize: size)
            .onChange(of: typing) { _, typing in showDone(typing) }
    }

    /// The + away from Today: a field over the keyboard on the right-hand page. Return adds
    /// the task to Today's list and keeps the field for the next; Done puts it away.
    func startQuickAdd() {
        if hapticsOn { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8)) { quickAdding = true }
    }

    var quickAddCard: some View {
        QuickAddCard(onAdd: { title in
            if store.addTypedAsking(title, understands: understandsPhrases) != nil { finisher.react(.added, in: store) }
        }, onClose: {
            withAnimation(reduceMotion ? nil : .snappy) { quickAdding = false }
        })
        // On the right-hand page, clear of the column.
        .padding(.leading, (isSpread ? foldX : 0) + inset)
        .padding(.trailing, (sidebarInStatusColumn ? screenInsets.trailing : 0) + inset)
        .padding(.bottom, keyboardUp ? keyboardRise + 14 : screenInsets.bottom + 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .ignoresSafeArea()
        .transition(.opacity.combined(with: .offset(y: 30)))
    }
}

/// The field the + opens away from Today, as a task row on a paper card.
private struct QuickAddCard: View {
    let onAdd: (String) -> Void
    let onClose: () -> Void

    var body: some View {
        let base = UIFont(name: Theme.avenirName(.medium), size: 17) ?? .systemFont(ofSize: 17)
        let font = UIFontMetrics(forTextStyle: .body).scaledFont(for: base)
        VStack(alignment: .leading, spacing: 2) {
            Text("New task for today")
                .font(Theme.text(13, .semibold))
                .foregroundStyle(Theme.faded)
                .padding(.leading, 48)
            HStack(spacing: 4) {
                SketchCheck(size: 20)
                    .opacity(0.4)
                    .frame(width: 44, height: 44)
                AddTaskField(placeholder: String(localized: "New task"), font: font, onClose: { _ in onClose() }, onSubmit: onAdd)
                    .frame(minHeight: 30)
            }
        }
        .padding(.top, 10)
        .padding(.trailing, 14)
        .padding(.bottom, 4)
        .notebookCard(tilted: false, taped: false)
    }
}

/// The paper circle the trash used to sit in, behind the control whose page is open. It
/// slides up or down the column to the next page's control as the page turns.
/// The pane of glass the column's controls sit on, where the pages run on under them.
/// The column, nudged by a page: it swells a little, as if the page pushed it up off the
/// paper, and settles back.
private struct ColumnLift: ViewModifier {
    let knocks: Int
    var still = false

    func body(content: Content) -> some View {
        if still {
            content
        } else {
            content.keyframeAnimator(initialValue: CGFloat(1), trigger: knocks) { view, scale in
                // From its foot, so it rises from where it stands.
                view.scaleEffect(scale, anchor: .bottom)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(1.035, duration: 0.09)
                    SpringKeyframe(1, duration: 0.35, spring: .init(duration: 0.35, bounce: 0.2))
                }
            }
        }
    }
}

private struct GlassPane: View {
    var body: some View {
        let shape = Capsule()
        // On pale paper clear glass all but vanishes, so it's lifted off the page: an ink
        // tint, a lit rim over a fine dark edge, and a soft shadow underneath.
        Group {
            if #available(iOS 26.0, *) {
                Color.clear.glassEffect(.regular.tint(Theme.ink.opacity(0.08)), in: shape)
            } else {
                shape.fill(.regularMaterial)
                    .overlay { shape.fill(Theme.ink.opacity(0.05)) }
            }
        }
        .overlay {
            shape.strokeBorder(
                LinearGradient(colors: [.white.opacity(0.9), .white.opacity(0.25)], startPoint: .top, endPoint: .bottom),
                lineWidth: 1.2)
        }
        .overlay { shape.inset(by: -0.5).stroke(Theme.ink.opacity(0.14), lineWidth: 0.5) }
        // Not over a fill: the glass has to see the pages that turn under it.
        .shadow(color: Theme.shadow.opacity(0.22), radius: 14, y: 6)
        .shadow(color: Theme.shadow.opacity(0.10), radius: 2, y: 1)
    }
}

/// The paper circle round the open page's control.
private struct RingLook: View {
    let size: CGFloat

    var body: some View {
        let circle = Circle()
        ZStack {
            circle.fill(Theme.slip)
            PencilStroke(shape: circle, opacity: 0.45, width: 1)
        }
        .frame(width: size, height: size)
        .shadow(color: Theme.shadow.opacity(0.18), radius: 5, y: 3)
        .frame(width: size + ColumnRing.room * 2, height: size + ColumnRing.room * 2)
    }
}

/// The column's one circle, sliding from control to control. It's UIKit's: Core Animation
/// carries the slide on by itself, while the pages are pictured for a turn and SwiftUI
/// stands still for a moment. (A SwiftUI slide stopped there, then jumped.)
private struct ColumnRing: UIViewRepresentable {
    /// Room round the circle for its shadow.
    static let room: CGFloat = 12
    /// The open page's control, in the column's space; nil hides the circle.
    let slot: CGRect?
    let size: CGFloat
    let springs: Bool

    func makeUIView(context: Context) -> RingView { RingView() }

    func updateUIView(_ view: RingView, context: Context) {
        view.place(at: slot.map { CGPoint(x: $0.midX, y: $0.midY) }, size: size, springs: springs)
    }

    final class RingView: UIView {
        private let ring = UIHostingController(rootView: RingLook(size: 0))
        private var placed = false

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            backgroundColor = .clear
            ring.view.backgroundColor = .clear
            ring.safeAreaRegions = []
            ring.view.isHidden = true
            addSubview(ring.view)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        func place(at center: CGPoint?, size: CGFloat, springs: Bool) {
            if ring.rootView.size != size {
                ring.rootView = RingLook(size: size)
                ring.view.bounds = CGRect(x: 0, y: 0, width: size + ColumnRing.room * 2,
                                          height: size + ColumnRing.room * 2)
            }
            guard let center else { ring.view.isHidden = true; placed = false; return }
            ring.view.isHidden = false
            guard placed, springs, ring.view.center != center else {
                UIView.performWithoutAnimation { ring.view.center = center }
                placed = true
                return
            }
            UIView.animate(withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.78, initialSpringVelocity: 0,
                           options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.ring.view.center = center
            }
        }
    }
}

/// Book cloth: fine threads running both ways, each a little uneven, and a few slubs.
private struct LinenWeave: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Canvas { ctx, box in
            var seed: UInt64 = 0xA24BAED4963EE407
            func next() -> CGFloat {
                seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
                return CGFloat(seed % 10_000) / 10_000
            }
            let dark = Color.black, light = Color.white
            var y: CGFloat = 0
            while y < box.height {
                var thread = Path()
                thread.move(to: CGPoint(x: 0, y: y))
                thread.addLine(to: CGPoint(x: box.width, y: y + (next() - 0.5) * 0.6))
                ctx.stroke(thread, with: .color(dark.opacity(0.035 + next() * 0.04)), lineWidth: 0.5)
                y += 1.6 + next() * 0.5
            }
            var x: CGFloat = 0
            while x < box.width {
                var thread = Path()
                thread.move(to: CGPoint(x: x, y: 0))
                thread.addLine(to: CGPoint(x: x + (next() - 0.5) * 0.6, y: box.height))
                ctx.stroke(thread, with: .color(light.opacity(0.05 + next() * 0.05)), lineWidth: 0.5)
                x += 1.6 + next() * 0.5
            }
            for _ in 0..<Int(box.width * box.height / 900) {
                let sx = next() * box.width, sy = next() * box.height
                var slub = Path()
                slub.move(to: CGPoint(x: sx, y: sy))
                slub.addLine(to: CGPoint(x: sx + 3 + next() * 6, y: sy))
                ctx.stroke(slub, with: .color(dark.opacity(0.05)), lineWidth: 0.8)
            }
        }
        .drawingGroup()
        .opacity(colorScheme == .dark ? 0.7 : 1)
    }
}
