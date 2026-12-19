import SwiftUI

/// Today in the side panel, laid out after the Finito sketches: the wordmark and controls,
/// Gazza's portrait behind the Up Next card, the open tasks, and the big + over the corner.
struct MacTodayView: View {
    @Environment(FinitoStore.self) var store
    @Environment(PanelModel.self) var model
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.dynamicTypeSize) var dynamicTypeSize

    @State var finisher = Finisher()
    @AppStorage(SettingsKey.understandPhrases) var understandsPhrases = true
    @AppStorage(SettingsKey.suggestUpNext) var suggestsUpNext = false
    @AppStorage(SettingsKey.meetingPrep) var prepsMeetings = false
    /// Bumped when a prep offer is answered, so the next meeting is looked at.
    @State var prepAnswers = 0
    /// The time Up Next suggestions are worked out for, moved on each minute.
    @State var hintClock = Date()
    @State var editingID: UUID?
    /// The task whose repeat popover is open.
    @State var repeatingID: UUID?
    /// A repeating task was just deleted: ask whether its repeat stops too.
    @State var stopRepeatAsk: Recurrence?
    @State var lastAddedID: UUID?
    @State var rowFrames: [UUID: CGRect] = [:]
    @State var drag: RowDrag?
    /// True while the pointer holds a drag, false again however it ends.
    @GestureState var reordering = false
    /// Where the rows' stack sits in the panel, to find the row a drag starts on.
    @State var stackOrigin: CGPoint = .zero
    @State var draft = ""
    /// A new task being typed in the row the + adds at the end of the list.
    @State var drafting = false
    /// The task the typing row sits under, after Return in a rename; nil for the end.
    @State var draftAfter: UUID?
    @FocusState var addFocused: Bool
    /// Watches for Backspace while the typing row has focus: the text field takes the key
    /// before SwiftUI's key handlers would see it.
    @State var backspaceWatch = MonitorBox()

    let inset: CGFloat = 28

    var showingToday: Bool { model.isVisible && model.route == nil }

    /// A live local reaction, or a quiet pose for the current workload.
    var reaction: GazzaReaction {
        finisher.reaction(in: store, drafting: drafting)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { _ in
                content()
            }
            .overlay(alignment: .top) {
                UndoSlip(finisher: finisher, store: store, inset: inset, hidden: drafting)
            }
            .overlay(alignment: .bottomLeading) {
                if !drafting && !store.later.isEmpty {
                    LaterLink(count: store.later.count) { model.route = .later }
                        .padding(.leading, inset)
                        .padding(.bottom, 28)
                        .transition(.opacity)
                }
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
        .gazzaSettles(finisher.gazza)
        .overlay { FlightLayer(finisher: finisher, store: store) }
        .finishing(finisher, store: store, showingToday: showingToday)
        .background {
            // ⌘Z undoes the last finished or removed task while its Undo slip is showing;
            // ⌘N adds a task.
            Button("Undo") { finisher.undoLatest(in: store) }
                .keyboardShortcut("z", modifiers: .command)
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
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
        .onChange(of: repeatingID) { _, _ in updateHold() }
        .onAppear {
            guard let id = model.finishOnReturn else { return }
            model.finishOnReturn = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                if let task = store.task(id) { complete(task) }
            }
        }
        // Planned for later from its popover: the row has gone, and its popover with it.
        .onChange(of: store.later.count) { _, _ in
            if let id = repeatingID, store.task(id) == nil { repeatingID = nil }
        }
        .onChange(of: stopRepeatAsk) { _, _ in updateHold() }
        .upNextHintClock($hintClock, on: suggestsUpNext || prepsMeetings)
        .askStopRepeating($stopRepeatAsk, store: store)
    }

    func updateHold() {
        model.holdOpen = !draft.trimmingCharacters(in: .whitespaces).isEmpty || editingID != nil
            || repeatingID != nil || stopRepeatAsk != nil
    }

    // MARK: Header

    var header: some View {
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
                            help: model.pinned ? String(localized: "Unpin: hide when the pointer leaves") : String(localized: "Pin: keep the panel open")) {
                    model.pinned.toggle()
                }
                CompletedButton(done: finisher.doneShown(in: store), landings: finisher.landings, frame: finisher.completedFrame) {
                    model.route = .completedTasks
                }
                    .help("Completed tasks and previous days")
                GlyphButton(kind: .settings, size: 22, help: String(localized: "Settings")) { model.route = .settings }
            }
        }
        .padding(.leading, inset)
        .padding(.trailing, 16)
        .padding(.top, 18)
    }

    // MARK: Content

    @ViewBuilder
    func content() -> some View {
        if store.tasks.isEmpty && !drafting {
            Group {
                if finisher.flights.isEmpty {
                    if finisher.isCleared(store) { cleared() } else { emptyWorkbench() }
                } else {
                    Color.clear
                }
            }
            .transition(TodaySwap.swap)
        } else {
            taskList()
                .transition(TodaySwap.swap)
        }
    }

    nonisolated static let scrollSpace = "taskScroll"

    func taskList() -> some View {
        // A plain stack rather than List: List is an NSTableView that grabs focus on
        // every click, which closed the rename field as soon as it opened.
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    TodayOverture(reaction: reaction, openCount: store.tasks.count, compact: true)
                        .padding(.horizontal, inset)
                        // The opaque note covers the portrait’s cropped lower edge.
                        .padding(.bottom, -6)
                        .zIndex(0)
                    rows()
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
    var draftSplit: Int { TodayOrder.draftSplit(in: displayedTasks, after: draftAfter) }

    func listedTask(_ task: TaskItem, index: Int) -> some View {
        let isDragged = drag?.id == task.id
        return taskRow(task, index: index, showsDivider: index > 0 && (index < displayedTasks.count - 1 || !store.filedToday.isEmpty))
            // While dragging, the row's own slot shows where it will land.
            .opacity(isDragged ? 0 : 1)
            .background(alignment: .topTrailing) {
                if index == 0 && !dynamicTypeSize.isAccessibilitySize {
                    GazzaTaskPortrait(pose: reaction.pose, lowerBody: true)
                        .frame(width: 168)
                }
            }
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

    /// A meeting to prep for, at the end of the list; none while typing or dragging.
    var prepOffer: MeetingPrep.Meeting? {
        _ = prepAnswers
        guard editingID == nil, !drafting, reordering == false, !store.tasks.isEmpty else { return nil }
        return MeetingPrepOffer.current(on: prepsMeetings, tasks: store.tasks + store.later, now: hintClock)
    }

    func rows() -> some View {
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
                    // At the end, with finished tasks right under it, ruled off like a task.
                    .overlay(alignment: .bottom) {
                        if split >= shown.count && !store.filedToday.isEmpty {
                            SketchRule(opacity: 0.61)
                                .padding(.leading, RowMetrics.checkCentre + 14)
                                .offset(y: 1)
                        }
                    }
            }
            ForEach(Array(shown.dropFirst(split)), id: \.element.id) { index, task in
                listedTask(task, index: index)
            }
            if let meeting = prepOffer {
                MeetingPrepRow(meeting: meeting, compact: true) {
                    withAnimation(.snappy) { _ = store.addPrep(for: meeting) }
                    prepAnswers += 1
                } dismiss: {
                    MeetingPrep.answer(meeting)
                    withAnimation(.snappy) { prepAnswers += 1 }
                }
                .transition(.opacity)
            }
            doneRows()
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

    /// Today's finished tasks under the list: a click brings one back.
    @ViewBuilder
    func doneRows() -> some View {
        let done = DoneToday.items(store)
        if !done.isEmpty {
            ForEach(done) { item in
                DoneToday.Row(item: item, compact: true, ruled: item.id != done.last?.id) { finisher.bringBack(item, in: store) }
                    .transition(.opacity)
            }
        }
    }

    func taskRow(_ task: TaskItem, index: Int, showsDivider: Bool) -> some View {
        MacTaskRow(
            task: task,
            isFirst: index == 0,
            isStruck: finisher.striking.contains(task.id),
            frameBook: finisher.frameBook,
            editingID: $editingID,
            onComplete: { complete(task) },
            onRename: { title in
                if store.renameReportingChange(task.id, to: title) { finisher.react(.edited, in: store) }
            },
            onDelete: { remove(task) },
            onMoveToTop: index == 0 ? nil : {
                if withAnimation(.snappy, { store.moveToTop(task.id) }) { finisher.react(.reordered, in: store) }
            },
            showsDivider: showsDivider,
            tapeHeld: drag != nil,
            onReturn: { openDraft(after: task.id) },
            onBackspaceEmpty: { removeCleared(task) },
            repeats: store.repeatRule(for: task.id) != nil,
            repeatingID: $repeatingID,
            moves: RowAction.moves(title: task.title, at: index, of: displayedTasks.count) {
                if withAnimation(.snappy, { store.moveToTop(task.id) }) { finisher.react(.reordered, in: store) }
            } move: { to in
                withAnimation(.snappy) { store.move(fromOffsets: [index], toOffset: to) }
                finisher.react(.reordered, in: store)
            },
            onPlan: { plan in
                if editingID == task.id { editingID = nil }
                withAnimation(.snappy) { store.setPlan(task.id, to: plan) }
            },
            onPostpone: { until in
                if editingID == task.id { editingID = nil }
                finisher.postpone(task, until, in: store)
            },
            onFocus: index == 0 ? {
                editingID = nil
                let timer = FocusTimer.shared
                if timer.isFocusing(on: task.id) { timer.retitle(task.title) } else { timer.start(task) }
                model.route = .focus
            } : nil,
            hint: upNextHint?.taskID == task.id ? upNextHint?.reason : nil
        )
    }

    func emptyWorkbench() -> some View {
        WorkbenchState(cleared: false, completedCount: 0, reaction: reaction, compact: true) {
            model.route = .completedTasks
        }
    }

    func cleared() -> some View {
        WorkbenchState(cleared: true, completedCount: store.filedToday.count, reaction: reaction, compact: true,
                       encores: store.encores, day: store.today) {
            model.route = .completedTasks
        }
    }

    // MARK: Finishing

    func complete(_ task: TaskItem) {
        if editingID == task.id { editingID = nil }
        finisher.complete(task, in: store, reduceMotion: reduceMotion)
    }
}

/// Holds an event monitor so its handler can remove it.
final class MonitorBox {
    var monitor: Any?
}
