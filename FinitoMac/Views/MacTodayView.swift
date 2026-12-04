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
    /// The dragged task is over the eraser (the + while dragging): letting go removes it.
    @State private var overEraser = false
    /// Where the + / eraser and the task list are, in the panel's window. Not observed.
    @State private var eraserBox = FrameBox()
    @State private var scrollBox = FrameBox()
    @State private var draft = ""
    /// A new task being typed in the row the + adds at the end of the list.
    @State private var drafting = false
    /// The task the typing row sits under, after Return in a rename; nil for the end.
    @State private var draftAfter: UUID?
    @FocusState private var addFocused: Bool
    /// Watches for Backspace while the typing row has focus: the text field takes the key
    /// before SwiftUI's key handlers would see it.
    @State private var backspaceWatch = MonitorBox()

    private let inset: CGFloat = 28

    private var showingToday: Bool { model.isVisible && model.route == nil }

    /// A live local reaction, or a quiet pose for the current workload.
    private var reaction: GazzaReaction {
        finisher.gazza.reaction ?? finisher.gazza.resting(open: store.tasks.count, completed: store.filedToday.count,
                                                            drafting: drafting)
    }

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
                    FloatingPlusButton(size: 52, erasing: drag != nil, eraserHot: overEraser, action: startDraft)
                        .help(drag != nil ? "Drop here to remove" : "Add a task (⌘N)")
                        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { eraserBox.frame = $0 }
                        .padding(.trailing, 24)
                        .padding(.bottom, 20)
                        .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .task(id: finisher.gazza.revision) {
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled else { return }
            finisher.gazza.settle()
        }
        .overlay { FlightLayer(finisher: finisher, store: store) }
        .finishing(finisher, store: store, showingToday: showingToday)
        .background {
            // ⌘Z undoes the last finished or removed task while its Undo slip is showing;
            // ⌘N adds a task.
            Button("Undo") { finisher.undoLatest(in: store) }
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
        .onChange(of: store.tasks.isEmpty) { _, empty in
            // The last task finished with an empty typing row still open: the row would
            // hold the list (and Gazza's overture) up instead of the cleared workbench.
            if empty && draft.trimmingCharacters(in: .whitespaces).isEmpty { endDraft(keepsReaction: true) }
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
                CompletedButton(done: finisher.doneShown(in: store), landings: finisher.landings, frame: finisher.completedFrame) {
                    model.route = .completedTasks
                }
                    .help("Completed tasks and previous days")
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
            Group {
                if finisher.flights.isEmpty {
                    if finisher.isCleared(store) { cleared(size) } else { emptyWorkbench(size) }
                } else {
                    Color.clear
                }
            }
            .transition(TodaySwap.swap)
        } else {
            taskList(size)
                .transition(TodaySwap.swap)
        }
    }

    private nonisolated static let scrollSpace = "taskScroll"

    private func taskList(_ size: CGSize) -> some View {
        // A plain stack rather than List: List is an NSTableView that grabs focus on
        // every click, which closed the rename field as soon as it opened.
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    TodayOverture(reaction: reaction, openCount: store.tasks.count, compact: true)
                        .padding(.horizontal, inset)
                        // The opaque note covers the portrait’s cropped lower edge.
                        .padding(.bottom, -6)
                        // Behind the cards (zIndex 1), unless the pose drapes over them.
                        .zIndex(reaction.pose.drapesOverCard ? 2 : 0)
                    rows(width: size.width)
                        .zIndex(1)
                        .swapVeiled()
                        .padding(.horizontal, inset)
                        // Room for the + over the corner.
                        .padding(.bottom, 90)
                }
            }
            .scrollIndicators(.never)
            // Tasks fade into the paper at the panel's foot and under the header, as on
            // iPhone, rather than stopping at a hard line. At rest nothing sits in the fades.
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.black.opacity(0), .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: 28)
                    Color.black
                    LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 56)
                }
            }
            .defaultScrollAnchor(.top)
            .coordinateSpace(.named(Self.scrollSpace))
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { scrollBox.frame = $0 }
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

    /// Where the typing row goes among the tasks: under the one Return was pressed in,
    /// or at the end.
    private var draftSplit: Int {
        guard let draftAfter, let i = displayedTasks.firstIndex(where: { $0.id == draftAfter }) else {
            return displayedTasks.count
        }
        return i + 1
    }

    private func listedTask(_ task: TaskItem, index: Int) -> some View {
        let isDragged = drag?.id == task.id
        return taskRow(task, index: index, showsDivider: index > 0 && index < displayedTasks.count - 1)
            // While dragging, the row's own slot shows where it will land.
            .opacity(isDragged ? 0 : 1)
            .background { if isDragged { DropPlaceholder() } }
            .background {
                GeometryReader { g in
                    Color.clear.preference(key: RowFramesKey.self,
                                           value: [task.id: g.frame(in: .named(Self.stackSpace))])
                }
            }
            .padding(.bottom, index == 0 ? 14 : 0)
            .id(task.id)
    }

    private func rows(width: CGFloat) -> some View {
        let shown = Array(displayedTasks.enumerated())
        let split = draftSplit
        return VStack(spacing: 0) {
            ForEach(Array(shown.prefix(split)), id: \.element.id) { index, task in
                listedTask(task, index: index)
            }
            if drafting {
                draftRow
                    .id("draft")
                    .padding(.top, store.tasks.isEmpty ? 16 : 0)
            }
            ForEach(Array(shown.dropFirst(split)), id: \.element.id) { index, task in
                listedTask(task, index: index)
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

    private func taskRow(_ task: TaskItem, index: Int, showsDivider: Bool) -> some View {
        MacTaskRow(
            task: task,
            isFirst: index == 0,
            isStruck: finisher.striking.contains(task.id),
            frameBook: finisher.frameBook,
            editingID: $editingID,
            onComplete: { complete(task) },
            onRename: { title in
                let before = store.task(task.id)?.title
                store.rename(task.id, to: title)
                if store.task(task.id)?.title != before {
                    finisher.gazza.respond(to: .edited, open: store.tasks.count, done: store.filedToday.count)
                }
            },
            onDelete: { remove(task) },
            onMoveToTop: index == 0 ? nil : {
                withAnimation(.snappy) { store.move(fromOffsets: IndexSet(integer: index), toOffset: 0) }
                finisher.gazza.respond(to: .reordered, open: store.tasks.count, done: store.filedToday.count)
            },
            showsDivider: showsDivider,
            tapeHeld: drag != nil,
            onReturn: { openDraft(after: task.id) },
            onBackspaceEmpty: { removeCleared(task) }
        )
    }

    private func emptyWorkbench(_ size: CGSize) -> some View {
        WorkbenchState(cleared: false, completedCount: 0, reaction: reaction, compact: true) {
            model.route = .completedTasks
        }
    }

    private func cleared(_ size: CGSize) -> some View {
        WorkbenchState(cleared: true, completedCount: store.filedToday.count, reaction: reaction, compact: true) {
            model.route = .completedTasks
        }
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
            watchBackspace(focused)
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
        finisher.gazza.respond(to: .drafting, open: store.tasks.count, done: store.filedToday.count)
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
    private func endDraft(animated: Bool = true, keepsReaction: Bool = false) {
        guard drafting else { return }
        draft = ""
        addFocused = false
        var transaction = Transaction(animation: animated && !reduceMotion ? .snappy : nil)
        transaction.disablesAnimations = !animated
        withTransaction(transaction) {
            drafting = false
            draftAfter = nil
        }
        // Nothing was added after all: Gazza's "more?!" has nothing left to be about.
        // Not when the list emptied by finishing: his applause stays.
        if store.tasks.isEmpty && !keepsReaction { finisher.gazza.settle() }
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
        // The first task on an empty list gets its Up Next card, taped on as it appears.
        if store.tasks.isEmpty { TapeRoll.rollNext() }
        withTransaction(still) {
            draft = ""
            if let task = store.add(text, after: draftAfter) {
                // Mid-list, the next row opens under the task just added.
                if draftAfter != nil { draftAfter = task.id }
                lastAddedID = task.id
                finisher.gazza.respond(to: .added, open: store.tasks.count, done: store.filedToday.count)
            }
        }
        return true
    }

    /// Return: add the task and keep a fresh row for the next one; Return on an empty row ends.
    private func addTask() {
        if commitDraft() { addFocused = true } else { endDraft() }
    }

    /// Return while renaming a task: a new task row opens right under it, as a new line
    /// does in a note. A row already open elsewhere keeps what was typed in it.
    private func openDraft(after id: UUID) {
        if drafting {
            commitDraft()
            endDraft(animated: false)
        }
        editingID = nil
        draftAfter = id
        startDraft()
    }

    /// Backspace on the empty typing row goes back to the task above, as in a note.
    private func watchBackspace(_ on: Bool) {
        if let monitor = backspaceWatch.monitor { NSEvent.removeMonitor(monitor) }
        backspaceWatch.monitor = nil
        guard on else { return }
        backspaceWatch.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let plain = event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty
            guard event.keyCode == 51, plain, addFocused, draft.isEmpty, editTaskAboveDraft() else { return event }
            return nil
        }
    }

    /// Backspace on the empty typing row: back to the task above it, caret at the end.
    /// The row closes itself once its field has lost focus to that task's.
    @discardableResult
    private func editTaskAboveDraft() -> Bool {
        guard let target = draftAfter ?? displayedTasks.last?.id else { return false }
        editingID = target
        return true
    }

    /// Backspace on a task whose title has been cleared: it goes, and the task above (or,
    /// for the first, the one below) is edited, as an empty line goes in a note.
    private func removeCleared(_ task: TaskItem) {
        guard let i = store.tasks.firstIndex(where: { $0.id == task.id }) else { return }
        let target = i > 0 ? store.tasks[i - 1].id : (i + 1 < store.tasks.count ? store.tasks[i + 1].id : nil)
        editingID = target
        remove(task)
    }

    /// Off the list, with an Undo slip (and ⌘Z) to bring it back.
    private func remove(_ task: TaskItem) {
        finisher.remove(task, in: store, animation: reduceMotion ? nil : .easeOut(duration: 0.18))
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
                    guard editingID == nil,
                          let from = store.tasks.firstIndex(where: {
                              rowFrames[$0.id]?.contains(startInStack(value.startLocation)) == true
                          }),
                          !finisher.striking.contains(store.tasks[from].id),
                          let row = rowFrames[store.tasks[from].id],
                          // Holding the circle finishes the task; only the rest of the row
                          // picks it up.
                          startInStack(value.startLocation).x > row.minX + 47 else { return }
                    drag = RowDrag(id: store.tasks[from].id, from: from, frames: rowFrames,
                                   stackTop: stackOrigin.y)
                }
                guard var current = drag, !current.settling else { return }
                // The pointer in the window, to test against the eraser.
                let pointer = CGPoint(x: scrollBox.frame.minX + value.location.x,
                                      y: scrollBox.frame.minY + value.location.y)
                let hot = !eraserBox.frame.isEmpty && eraserBox.frame.insetBy(dx: -14, dy: -14).contains(pointer)
                if hot != overEraser {
                    if hot { NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now) }
                    withAnimation(.snappy(duration: 0.18)) { overEraser = hot }
                }
                // Over the eraser the slot stays put: no shuffling for a task about to go.
                if hot { return }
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
        if overEraser, let task = store.task(current.id) {
            // Dropped on the eraser: the task goes, with an Undo slip (and ⌘Z).
            overEraser = false
            remove(task)
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { drag = nil }
            return
        }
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
                    finisher.gazza.respond(to: .reordered, open: store.tasks.count, done: store.filedToday.count)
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
                // Over the eraser it shrinks toward it: letting go will rub it out.
                .scaleEffect(overEraser ? 0.6 : 1, anchor: .trailing)
                .opacity(overEraser ? 0.55 : 1)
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
