import SwiftUI

/// The panel's root: Today, or one of the pages pushed over it.
struct PanelRootView: View {
    @Environment(PanelModel.self) private var model

    var body: some View {
        ZStack {
            if let route = model.route {
                MacSubpage(route: route)
                    .transition(.move(edge: .trailing))
            } else {
                MacTodayView()
                    .transition(.move(edge: .leading))
            }
        }
        .animation(.snappy(duration: 0.22), value: model.route)
        .font(Theme.text(14, .regular))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { SketchPaper() }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 16, style: .continuous))
        .overlay {
            PencilStroke(shape: UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 16, style: .continuous),
                         opacity: 0.77)
                .padding(1.5)
        }
        .onExitCommand {
            if model.route != nil { model.route = nil } else { model.close() }
        }
    }
}

/// Today in the side panel, laid out after the Finito sketches: the wordmark and controls,
/// Gazza's portrait behind the Up Next card, the open tasks, and the big + over the corner.
struct MacTodayView: View {
    @Environment(FinitoStore.self) private var store
    @Environment(PanelModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var finisher = Finisher()
    @State private var editingID: UUID?
    @State private var lastAddedID: UUID?
    @State private var rowFrames: [UUID: CGRect] = [:]
    @State private var drag: RowDrag?
    /// True while the pointer holds a drag, false again however it ends.
    @GestureState private var reordering = false
    /// Where the rows' stack sits in the panel, to find the row a drag starts on.
    @State private var stackOrigin: CGPoint = .zero
    @State private var holdingDeleteID: UUID?
    @State private var draft = ""
    /// A new task being typed in the row the + adds at the end of the list.
    @State private var drafting = false
    @FocusState private var addFocused: Bool

    private let inset: CGFloat = 28

    private var showingToday: Bool { model.isVisible && model.route == nil }

    /// Ten or more open: Gazza is overwhelmed.
    private var isCrowded: Bool { store.tasks.count >= TodayHero.crowd }

    var body: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { geometry in
                content(in: geometry.size)
            }
            .overlay(alignment: .top) {
                UndoSlip(finisher: finisher, store: store, inset: inset, hidden: drafting)
            }
            .overlay(alignment: .bottomTrailing) {
                if !drafting {
                    FloatingPlusButton(size: 52, action: startDraft)
                        .help("Add a task (⌘N)")
                        .padding(.trailing, 24)
                        .padding(.bottom, 20)
                        .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .overlay { FlightLayer(finisher: finisher, store: store) }
        .finishing(finisher, store: store, showingToday: showingToday)
        .background {
            // ⌘Z undoes the last finished task while the Undo slip is showing; ⌘N adds a task.
            Button("Undo") { if let receipt = finisher.receipt { finisher.undo(receipt, in: store) } }
                .keyboardShortcut("z", modifiers: .command)
                .opacity(0)
                .allowsHitTesting(false)
            Button("Add a task", action: startDraft)
                .keyboardShortcut("n", modifiers: .command)
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .onChange(of: model.focusToken) { _, _ in if model.route == nil { startDraft() } }
        .onChange(of: model.isVisible) { _, visible in
            // An empty field doesn't outlive the panel; a half-typed task does.
            if !visible && draft.trimmingCharacters(in: .whitespaces).isEmpty { endDraft() }
        }
        .onChange(of: draft) { _, _ in updateHold() }
        .onChange(of: editingID) { _, _ in updateHold() }
    }

    private func updateHold() {
        model.holdOpen = !draft.trimmingCharacters(in: .whitespaces).isEmpty || editingID != nil
    }

    // MARK: Header

    private var header: some View {
        @Bindable var model = model
        return HStack(alignment: .center, spacing: 0) {
            Image(decorative: "FinitoWordmark")
                .resizable()
                .scaledToFit()
                .frame(width: 124, height: 52, alignment: .leading)
                .accessibilityElement()
                .accessibilityLabel("Finito")
                .accessibilityIdentifier("finitoWordmark")
            Spacer()
            HStack(spacing: 10) {
                GlyphButton(kind: model.pinned ? .pinFilled : .pin, size: 18, active: model.pinned,
                            help: model.pinned ? "Unpin: hide when the pointer leaves" : "Pin: keep the panel open") {
                    model.pinned.toggle()
                }
                TrayButton(done: finisher.doneShown(in: store), landings: finisher.landings, frame: finisher.trayFrame) {
                    model.route = .todayTray
                }
                    .help("Today’s tray and earlier days")
                GlyphButton(kind: .settings, size: 22, help: "Settings") { model.route = .settings }
            }
        }
        .padding(.leading, inset)
        .padding(.trailing, 16)
        .padding(.top, 18)
    }

    // MARK: Content

    @ViewBuilder
    private func content(in size: CGSize) -> some View {
        if store.tasks.isEmpty && !drafting {
            if finisher.flights.isEmpty {
                if finisher.isCleared(store) { cleared(size) } else { emptyWorkbench(size) }
            } else {
                Color.clear
            }
        } else {
            taskList(size)
                // Out quickly so it doesn't overlap Gazza's entrance; back in with a gentle rise.
                .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 14)),
                                        removal: .opacity.animation(.easeOut(duration: 0.1))))
        }
    }

    private nonisolated static let scrollSpace = "taskScroll"

    private func taskList(_ size: CGSize) -> some View {
        // A plain stack rather than List: List is an NSTableView that grabs focus on
        // every click, which closed the rename field as soon as it opened.
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    // Gazza scrolls away with the tasks; his portrait runs on behind the Up Next card.
                    TodayHero(width: size.width, crowded: isCrowded)
                        .zIndex(-1)
                    rows(width: size.width)
                        .padding(.horizontal, inset)
                        // Room for the + over the corner.
                        .padding(.bottom, 90)
                }
            }
            .scrollIndicators(.never)
            // Gazza and the tasks sit at the bottom of the panel; space goes on top.
            .defaultScrollAnchor(.bottom)
            .coordinateSpace(.named(Self.scrollSpace))
            .onChange(of: lastAddedID) { _, _ in
                // Instantly, so adding doesn't set the rows sliding.
                proxy.scrollTo("draft", anchor: .bottom)
            }
            .onChange(of: drafting) { _, on in
                guard on else { return }
                withAnimation(.snappy) { proxy.scrollTo("draft", anchor: .bottom) }
            }
        }
    }

    private func rows(width: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(displayedTasks.enumerated()), id: \.element.id) { index, task in
                let isDragged = drag?.id == task.id
                taskRow(task, index: index, showsDivider: index > 0 && index < displayedTasks.count - 1,
                        heroBehind: index == 0 && !isCrowded ? (width, inset) : nil)
                    // While dragging, the row's own slot shows where it will land.
                    .opacity(isDragged ? 0 : 1)
                    .background { if isDragged { DropPlaceholder() } }
                    .background {
                        GeometryReader { g in
                            Color.clear.preference(key: RowFramesKey.self,
                                                   value: [task.id: g.frame(in: .named(Self.stackSpace))])
                        }
                    }
                    .padding(.bottom, index == 0 ? 9 : 0)
                    .id(task.id)
            }
            if drafting {
                draftRow
                    .id("draft")
                    .padding(.top, store.tasks.isEmpty ? 16 : 0)
            }
        }
        .coordinateSpace(.named(Self.stackSpace))
        .onPreferenceChange(RowFramesKey.self) { rowFrames = $0 }
        .onGeometryChange(for: CGPoint.self, of: { $0.frame(in: .named(Self.scrollSpace)).origin }) {
            stackOrigin = $0
        }
        // On the stack, not the rows: a row dragged to the top becomes the Up Next card,
        // and a gesture on the row would be torn down with it mid-drag.
        .simultaneousGesture(reorderGesture)
        // Ended or cancelled, the lifted row settles into its slot.
        .onChange(of: reordering) { _, active in
            if !active { finishDrag() }
        }
        .overlay(alignment: .topLeading) { liftedRow }
    }

    private func taskRow(_ task: TaskItem, index: Int, showsDivider: Bool,
                         heroBehind: (width: CGFloat, inset: CGFloat)? = nil) -> some View {
        MacTaskRow(
            task: task,
            isFirst: index == 0,
            isStruck: finisher.striking.contains(task.id),
            frameBook: finisher.frameBook,
            editingID: $editingID,
            onComplete: { complete(task) },
            onRename: { store.rename(task.id, to: $0) },
            onDelete: { withAnimation(.snappy) { store.delete(task.id) } },
            onMoveToTop: index == 0 ? nil : {
                withAnimation(.snappy) { store.move(fromOffsets: IndexSet(integer: index), toOffset: 0) }
            },
            onDeleteHold: { holdingDeleteID = $0 ? task.id : nil },
            showsDivider: showsDivider,
            heroBehind: heroBehind
        )
    }

    private func emptyWorkbench(_ size: CGSize) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)
            Image(decorative: "GazzaSceptical")
                .resizable()
                .scaledToFit()
                .frame(width: size.width - 50, height: min(302, size.height * 0.45))
            Text("A clear workbench.")
                .font(Theme.text(28, .heavy))
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .padding(.top, 28)
            Text("Add a task to get started.")
                .font(Theme.text(16))
                .foregroundStyle(Theme.faded)
                .padding(.top, 12)
            Spacer(minLength: 12)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, inset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// List cleared: Gazza's moment with "All done!" under it, the group centred on the page.
    private func cleared(_ size: CGSize) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)
            GazzaMoment(kind: .cleared, width: size.width, height: size.height - 140, inset: inset,
                        celebrationID: finisher.celebration.clearID)
            Text("All done!")
                .font(Theme.text(28, .heavy))
                .foregroundStyle(Theme.ink)
                .padding(.top, 20)
                .accessibilityIdentifier("workbenchStatus")
            Text("A new day tomorrow.")
                .font(Theme.hand(19))
                .foregroundStyle(Theme.faded)
                .padding(.top, 6)
            Spacer(minLength: 12)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Adding

    /// The row the + adds at the end of the list: an empty task waiting for its title. Return
    /// keeps it for the next one; leaving it empty (or Esc) takes it away again.
    private var draftRow: some View {
        HStack(spacing: 0) {
            SketchCheck(size: 20)
                .opacity(0.4)
                .frame(width: 28, height: 28)
                .padding(.leading, 13)
            TextField("New task", text: $draft)
                .textFieldStyle(.plain)
                .font(Theme.text(17, .medium))
                .foregroundStyle(Theme.ink)
                .focused($addFocused)
                .onSubmit(addTask)
                .onKeyPress(.escape) {
                    draft = ""
                    endDraft()
                    return .handled
                }
                .accessibilityIdentifier("addTaskField")
                .padding(.leading, 9)
        }
        .frame(minHeight: 45)
        .transition(.opacity)
        .onChange(of: addFocused) { _, focused in
            // Clicking away keeps what was typed; an empty row goes away.
            guard !focused && drafting else { return }
            if commitDraft() {
                endDraft(animated: false)
            } else {
                // Not until the click is over: the list sits at the bottom of the panel, so
                // the row leaving moves every task down, and the click (say, on a task's
                // circle) would end up off its target and do nothing.
                afterMouseUp { if !addFocused { endDraft() } }
            }
        }
    }

    private func startDraft() {
        guard !drafting else { addFocused = true; return }
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8)) {
            drafting = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { addFocused = true }
    }

    /// Runs `action` once the mouse button is up and the click has reached its target.
    private func afterMouseUp(_ action: @escaping @MainActor () -> Void) {
        guard NSEvent.pressedMouseButtons != 0 else { action(); return }
        let box = MonitorBox()
        box.monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseUp, .rightMouseUp]) { event in
            if let monitor = box.monitor { NSEvent.removeMonitor(monitor) }
            box.monitor = nil
            // After the event has been delivered, so the button under it acts first.
            DispatchQueue.main.async { action() }
            return event
        }
    }

    /// Takes the typing row away. When its text has just become a task, it goes at once:
    /// the task stands where the row was, and fading the row would look like the task leaving.
    private func endDraft(animated: Bool = true) {
        guard drafting else { return }
        draft = ""
        addFocused = false
        var transaction = Transaction(animation: animated && !reduceMotion ? .snappy : nil)
        transaction.disablesAnimations = !animated
        withTransaction(transaction) { drafting = false }
    }

    /// Adds what's typed as a task. Returns false when there's nothing to add.
    @discardableResult
    private func commitDraft() -> Bool {
        let text = draft.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return false }
        // The typed row becomes the task where it stands, and the empty row moves under it:
        // no animation, so nothing seems to slide or fade.
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            draft = ""
            if let task = store.add(text) { lastAddedID = task.id }
        }
        return true
    }

    /// Return: add the task and keep a fresh row for the next one; Return on an empty row ends.
    private func addTask() {
        if commitDraft() { addFocused = true } else { endDraft() }
    }

    // MARK: Reordering

    private static let stackSpace = "taskStack"

    /// The tasks in the order shown: during a drag, the dragged task sits at its drop position.
    private var displayedTasks: [TaskItem] {
        guard let drag, let i = store.tasks.firstIndex(where: { $0.id == drag.id }) else { return store.tasks }
        var tasks = store.tasks
        let moving = tasks.remove(at: i)
        tasks.insert(moving, at: min(drag.to, tasks.count))
        return tasks
    }

    private func startInStack(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x - stackOrigin.x, y: point.y - stackOrigin.y)
    }

    private var reorderGesture: some Gesture {
        // Measured against the panel, not the list: the list can change height as rows swap
        // places, and the pointer's distance mustn't change with it.
        DragGesture(minimumDistance: 4, coordinateSpace: .named(Self.scrollSpace))
            .updating($reordering) { _, active, _ in active = true }
            .onChanged { value in
                if drag == nil {
                    // The task under the pointer where the drag began; none on the add row.
                    guard editingID == nil, holdingDeleteID == nil,
                          let from = store.tasks.firstIndex(where: {
                              rowFrames[$0.id]?.contains(startInStack(value.startLocation)) == true
                          }),
                          !finisher.striking.contains(store.tasks[from].id) else { return }
                    drag = RowDrag(id: store.tasks[from].id, from: from, frames: rowFrames,
                                   stackTop: stackOrigin.y)
                }
                guard var current = drag, !current.settling else { return }
                if current.track(value.translation.height, order: store.tasks.map(\.id)) {
                    withAnimation(.snappy(duration: 0.2)) { drag = current }
                } else {
                    drag = current
                }
            }
    }

    /// Settle the lifted row into the placeholder, then commit the move.
    private func finishDrag() {
        guard var current = drag, !current.settling else { return }
        current.settle(into: rowFrames[current.id], stackTop: stackOrigin.y)
        withAnimation(.snappy(duration: 0.18)) {
            drag = current
        } completion: {
            var noAnimation = Transaction()
            noAnimation.disablesAnimations = true
            withTransaction(noAnimation) {
                // Where the task is now: a sync may have moved it while it was held.
                if let from = store.tasks.firstIndex(where: { $0.id == current.id }),
                   let move = RowDrag.move(from: from, to: current.to, count: store.tasks.count) {
                    store.move(fromOffsets: move.offsets, toOffset: move.destination)
                }
                drag = nil
            }
        }
    }

    /// The dragged task, following the pointer: a Limone slip with a grip, as in the sketch.
    /// Over the top slot it grows into the Up Next card, to show where it will land.
    @ViewBuilder
    private var liftedRow: some View {
        if let drag, let task = store.tasks.first(where: { $0.id == drag.id }),
           let start = drag.frames[drag.id] {
            LiftedSlip(task: task, upNext: drag.to == 0, width: start.width)
                // Centred on the pointer's track, so it grows and shrinks about the middle.
                // Stays inside the list.
                .position(x: start.midX, y: max(start.height / 2, drag.centre(stackTop: stackOrigin.y)))
                .allowsHitTesting(false)
                .transition(.identity)
        }
    }

    // MARK: Finishing

    private func complete(_ task: TaskItem) {
        if editingID == task.id { editingID = nil }
        finisher.complete(task, in: store, reduceMotion: reduceMotion)
    }
}

/// A hand-drawn toolbar glyph with a hover state.
struct GlyphButton: View {
    let kind: SketchGlyphKind
    var size: CGFloat = 20
    var active = false
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            SketchGlyph(kind: kind, size: size, color: active ? Theme.accent : Theme.ink)
                .frame(width: 34, height: 34)
                .background(hovering ? Theme.rule.opacity(0.45) : .clear, in: SketchShape(radius: 8))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

/// Holds an event monitor so its handler can remove it.
private final class MonitorBox {
    var monitor: Any?
}
