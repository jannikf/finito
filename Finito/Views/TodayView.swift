import SwiftUI
import UIKit

/// Today: compact Gazza overture, a taped paper Up Next card, and the original task controls.
struct TodayView: View {
    @Environment(FinitoStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true

    @State private var finisher = Finisher()
    @State private var editingID: UUID?
    /// The corner button shows Done: once typing has begun and the keyboard has landed.
    @State private var doneShown = false
    @FocusState private var focusedTask: UUID?
    @State private var handingOver: UUID?
    /// Drives Done's place, so it rides up and down with the keyboard.
    @State private var keyboardUp = false
    /// Set while the typing row closes because the last task was just finished.
    @State private var finishingLast = Flag()
    /// Room under the list's last row for Done and the keyboard, which the list runs on
    /// under. It goes only once the list has glided back down after the keyboard.
    @State private var listRoom: CGFloat = 0
    /// The on-screen keyboard's height the last time it came up (a typical one to begin with),
    /// so + can make room for it before it arrives.
    @State private var lastKeyboardHeight: CGFloat = 336
    @State private var keyboardHeight: CGFloat = 0
    /// The same, eased along with the keyboard, for Done riding on it.
    @State private var keyboardRise: CGFloat = 0
    @State private var listHandle = ListHandle()
    @State private var lastAddedID: UUID?

    @State private var showSettings = false
    /// A past day opened from completed tasks.
    @State private var openDay: ArchiveDay?
    @State private var showAllDays = false
    @State private var showTrash = false
    /// A new task being typed in the row the + adds at the end of the list.
    @State private var drafting = false
    /// Counts the times the + opened a typing row. Each one is a new row, so a quick + after
    /// closing one doesn't bring back the old field as it fades, which wouldn't take the keyboard.
    @State private var draftNumber = 0
    /// The task the typing row stands under; nil puts it at the end of the list.
    @State private var draftAfter: UUID?
    /// Today first, completed tasks to its right. Screenshots can start on completed work with
    /// -FinitoShowCompleted.
    private enum Page: Hashable { case today, completed }
    @State private var page: Page = Launch.has(.showCompleted) ? .completed : .today

    /// Where the list sits on screen: the lifted slip is drawn over it. Kept out of view
    /// state, so turning the page doesn't redraw Today on every frame.
    @State private var listBox = FrameBox()
    @State private var ruleBook = RuleBook()
    /// Where the typing row and the keyboard are on screen, so the list scrolls only when
    /// the row would end up under them. Kept out of view state, like `listBox`.
    @State private var draftBox = FrameBox()
    @State private var keyboardBox = FrameBox()
    @State private var drag: RowDrag?
    /// Where the finger was when the task lifted, and where it is now, on screen.
    @State private var dragStartY: CGFloat = 0
    @State private var dragPointY: CGFloat = 0
    /// How far the list is scrolled now, while a task is carried; it scrolls by itself near
    /// its edges. The drag's `stackTop` is how far it was scrolled at the lift.
    @State private var dragScroll: CGFloat = 0

    private let inset: CGFloat = 23
    /// The list's own side margin. The rows' insets are that much less, so the tasks sit
    /// where they did, while the swipe's Delete button, which iOS puts at the row's very
    /// edge, stands in from the screen's edge.
    private static let listEdge: CGFloat = 12
    private var rowInset: CGFloat { inset - Self.listEdge }
    /// Done's height and the gap under it, kept clear of whatever is being typed.
    static let doneRoom: CGFloat = 76
    /// Room kept between the row being typed in and Done above the keyboard.
    static let typingClearance: CGFloat = 12
    /// How far above the screen's bottom edge the tasks start fading into the paper.
    static let bottomFade: CGFloat = 56
    /// How far below the header the tasks fade in as they scroll up from under it.
    static let topFade: CGFloat = 28
    /// The screen's safe area (status bar, home indicator; not the keyboard), measured
    /// outside the pager, which doesn't pass it on to its pages reliably.
    @State private var screenInsets = EdgeInsets()

    private var showingToday: Bool {
        scenePhase == .active && page == .today && !showSettings && openDay == nil && !showAllDays && !showTrash
    }

    /// A live local reaction, or a quiet pose for the current workload.
    private var reaction: GazzaReaction {
        finisher.gazza.reaction ?? finisher.gazza.resting(open: store.tasks.count, completed: store.filedToday.count,
                                                            drafting: drafting)
    }

    var body: some View {
        NavigationStack {
            TabView(selection: $page) {
                // Each page fills the screen and places itself with the measured insets; the
                // pager's own safe area is ignored, as it isn't passed on reliably.
                todayPage
                    .padding(.top, screenInsets.top)
                    .background { PagerEdgesStayPut() }
                    // The keyboard too: shrinking the page for it at once cut the list off
                    // above the keyboard while it was still rising. Done and the list make
                    // room for it themselves, in step with it.
                    .ignoresSafeArea([.container, .keyboard])
                    .tag(Page.today)
                CompletedTasksView(onToday: { withAnimation(.snappy) { page = .today } },
                                   onOpenDay: { openDay = $0 },
                                   onOpenAllDays: { showAllDays = true })
                    .safeAreaPadding(.bottom, screenInsets.bottom)
                    .padding(.top, screenInsets.top)
                    .ignoresSafeArea(.container)
                    .tag(Page.completed)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            // The pages can only reach the screen's bottom edge if the pager does. It fills the
            // whole screen (extended at the bottom alone, it centres its pages and lifts them),
            // and each page gets the safe area back above. Nor does it shrink for the keyboard:
            // the Today page makes room for that itself.
            .ignoresSafeArea([.container, .keyboard])
            .background {
                GeometryReader { screen in
                    Color.clear.onAppear { screenInsets = screen.safeAreaInsets }
                        .onChange(of: screen.safeAreaInsets) { _, insets in screenInsets = insets }
                }
                .ignoresSafeArea(.keyboard)
            }
            // A carried task holds the list and the pages still.
            .scrollDisabled(drag != nil)
            .background { SketchPaper().ignoresSafeArea() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $openDay) { ArchiveDayView(day: $0) }
            .navigationDestination(isPresented: $showAllDays) { AllDaysView() }
            .navigationDestination(isPresented: $showTrash) { TrashView() }
        }
        .task(id: finisher.gazza.revision) {
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled else { return }
            finisher.gazza.settle()
        }
        .overlay { FlightLayer(finisher: finisher, store: store).ignoresSafeArea() }
        .finishing(finisher, store: store, showingToday: showingToday)
        .fullScreenCover(isPresented: $showSettings) { SettingsView() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { store.refreshDay() } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            store.refreshDay()
        }
        .onChange(of: store.tasks.isEmpty) { _, empty in
            // The last task finished with the typing row still up: the row would hold the
            // list (and Gazza's overture) up instead of the cleared workbench. Closing the
            // field is as tapping away: anything typed is kept.
            // The keyboard goes first, while the list that follows it is still here to hear.
            guard empty && drafting else { return }
            finishingLast.on = true
            endTyping()
            finishingLast.on = false
            endDraft(keepsReaction: true)
        }
        .onChange(of: finisher.isCleared(store)) { _, closed in
            if closed {
                UIAccessibility.post(notification: .announcement, argument: "All done")
            }
        }
    }

    private var todayPage: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { geometry in
                content(in: geometry.size)
                    .overlay(alignment: .bottomLeading) {
                        // The trash, across from the +, centred on its line. Away while typing:
                        // the keyboard has the bottom of the page then.
                        TrashButton(count: finisher.trashShown(in: store), bounce: finisher.binLandings) { showTrash = true }
                            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { finisher.trashFrame.frame = $0 }
                            // Mirrors the + across the page, centred on its line.
                            .padding(.leading, 22)
                            .padding(.bottom, screenInsets.bottom + 5)
                            .opacity(drafting || editingID != nil ? 0 : 1)
                            .allowsHitTesting(!(drafting || editingID != nil))
                            .animation(.easeOut(duration: 0.15), value: drafting || editingID != nil)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        // + while browsing; Done while typing, just above the keyboard. The page
                        // runs under the home indicator, so the button stands clear of it.
                        PlusDoneButton(isTyping: drafting || editingID != nil, isDone: doneShown,
                                       onAdd: startDraft, onDone: endTyping)
                            .onChange(of: drafting || editingID != nil) { _, typing in showDone(typing) }
                            .padding(.trailing, 22)
                            // Resting on the home indicator's line, or 14 above the keyboard.
                            .padding(.bottom, keyboardUp ? keyboardRise + 14 : screenInsets.bottom)
                    }
            }
            .overlay(alignment: .top) {
                UndoSlip(finisher: finisher, store: store, inset: inset, hidden: drafting || editingID != nil)
            }
        }
        .background { SketchPaper().ignoresSafeArea() }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: 0) {
            Image(decorative: "FinitoWordmark")
                .resizable()
                .scaledToFit()
                .frame(width: 129, height: 52, alignment: .leading)
                .accessibilityElement()
                .accessibilityLabel("Finito")
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("finitoWordmark")
            Spacer()
            CompletedButton(done: finisher.doneShown(in: store), landings: finisher.landings, frame: finisher.completedFrame) {
                withAnimation(.snappy) { page = .completed }
            }
            .frame(width: 44, height: 44)
            .padding(.trailing, 14)
            Button { showSettings = true } label: {
                SketchGlyph(kind: .settings, size: 22).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Settings")
            .padding(.trailing, -11)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, inset)
        .padding(.top, 7)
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

    private func taskList(_ size: CGSize) -> some View {
        ScrollViewReader { proxy in
            List {
                TodayOverture(reaction: reaction, openCount: store.tasks.count)
                    .padding(.horizontal, rowInset)
                    .padding(.bottom, -6)
                    .zIndex(0)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                let shown = Array(displayedTasks.enumerated())
                let split = draftSplit
                // The typing row sits between two runs of tasks, rather than inside the first,
                // so it stays the same row (and keeps the keyboard) as Return adds tasks above it.
                ForEach(Array(shown.prefix(split)), id: \.element.id) { index, task in
                    listedTask(task, index: index)
                }
                // iOS 17 has no long-press recognizer for SwiftUI, so it keeps the system drag.
                .onMove(perform: TaskReorderPress.isAvailable ? nil : { from, to in moveTasks(from, to) })
                if drafting {
                    draftRow
                        .swapVeiled()
                        .zIndex(1)
                        .id(draftNumber)
                        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { draftBox.frame = $0 }
                        .listRowInsets(EdgeInsets(top: 0, leading: rowInset, bottom: store.tasks.isEmpty ? 14 : 0, trailing: rowInset))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    // A little room under the typing row at the end; the inset below keeps Done
                    // clear. Between tasks it takes no room, and only marks where the row ends.
                    Color.clear
                        .frame(height: split < shown.count ? 0 : 12)
                        .id("draftEnd")
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .accessibilityHidden(true)
                }
                ForEach(Array(shown.dropFirst(split)), id: \.element.id) { index, task in
                    listedTask(task, index: index)
                }
                .onMove(perform: TaskReorderPress.isAvailable ? nil : { from, to in
                    moveTasks(IndexSet(from.map { $0 + split }), to + split)
                })
            }
            .listStyle(.plain)
            // Narrower than the page by listEdge each side: see `listEdge`.
            .padding(.horizontal, Self.listEdge)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .environment(\.defaultMinListRowHeight, 0)
            .contentMargins(.bottom, 90, for: .scrollContent)
            // The ruled lines between tasks, drawn over the list rather than in the rows, so a
            // swipe to Delete slides the task and leaves its line where it is.
            .overlay {
                RuledLines(book: ruleBook, ids: ruledIDs,
                           leading: Self.listEdge + rowInset + RowMetrics.checkCentre + 20, trailing: Self.listEdge + rowInset)
            }
            // While typing, Done stands over the bottom of the list, just above the keyboard.
            // The inset keeps the field being typed in, new or renamed, above both. The list
            // itself runs on under the keyboard rather than shrinking out of its way at once,
            // which left bare paper above the keyboard as it rose.
            // Inside the edge-reaching below, or the list would ignore this room as well.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: max(listRoom, drafting || editingID != nil ? Self.doneRoom : 0))
            }
            // Tasks scroll on under the home indicator to the screen's edge, fading into the
            // paper on the way rather than stopping at a hard line; at the top they fade out
            // under the header the same way. At rest nothing sits in the top fade.
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.black.opacity(0), .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: Self.topFade)
                    Color.black
                    LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                        // Not while typing: the list then ends at the keyboard, right under
                        // the row being typed into.
                        .frame(height: drafting || editingID != nil ? 0 : Self.bottomFade)
                }
            }
            .ignoresSafeArea([.container, .keyboard], edges: .bottom)
            // On the list, not the rows: a row carried to the top becomes the Up Next card,
            // and a gesture on the row could be torn down with it mid-drag.
            .modifier(TaskReorderPress.Attach(canBegin: { liftableIndex(at: $0) != nil }, onPress: reorderPress))
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { listBox.frame = $0 }
            .background { PagerSwipeGuard(handle: listHandle) }
            .overlay(alignment: .topLeading) { liftedRow }
            // After the row has moved, and only if it has gone under the keyboard or Done.
            // Scrolling every time snapped the header up even with room to spare.
            .onChange(of: lastAddedID) { _, _ in
                DispatchQueue.main.async { revealDraft(proxy) }
            }
            .onChange(of: drafting) { _, on in
                guard on else { draftBox.frame = .zero; return }
                // With the keyboard on its way, it lifts the row as it rises. Scrolling here
                // as well set two moves going: the list went up, snapped back as the
                // keyboard's lift started from where it had been, and went up again.
                if keyboardBox.frame.height > 0 {
                    DispatchQueue.main.async { revealDraft(proxy) }
                } else {
                    // No keyboard came (a hardware one, say): show the row anyway.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        if keyboardBox.frame.height == 0 { revealDraft(proxy) }
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
                let end = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect) ?? .zero
                let screen = listHandle.list?.window?.bounds.height ?? .greatestFiniteMagnitude
                let up = end.height > 0 && end.minY < screen
                keyboardBox.frame = up ? end : .zero
                // The room under the list is empty, so it changes at once; animating it fought
                // the lift below. Done rides along with the keyboard.
                var still = Transaction()
                still.disablesAnimations = true
                withTransaction(still) {
                    keyboardHeight = up ? end.height : 0
                    if up {
                        listRoom = Self.doneRoom + end.height
                        lastKeyboardHeight = end.height
                    }
                }
                if !up { settleList() }
                if up != keyboardUp || keyboardRise != keyboardHeight {
                    withAnimation(KeyboardMotion.animation) {
                        keyboardUp = up
                        keyboardRise = keyboardHeight
                    }
                }
                // Lift the row being typed in as the keyboard rises, in step with it, rather
                // than waiting for the keyboard to land and scrolling after.
                if up { liftTypingRow(above: end.minY) }
                // Done as the keyboard settles, not once it has stopped: "did show" came a
                // beat after the keyboard looked still, and the morph felt late.
                if up && !doneShown && (drafting || editingID != nil) {
                    let rise = (note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double) ?? 0.25
                    DispatchQueue.main.asyncAfter(deadline: .now() + rise * 0.7) {
                        if drafting || editingID != nil { doneShown = true }
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                keyboardBox.frame = .zero
                var still = Transaction()
                still.disablesAnimations = true
                withTransaction(still) { keyboardHeight = 0 }
                settleList()
                withAnimation(KeyboardMotion.animation) {
                    keyboardUp = false
                    keyboardRise = 0
                }
            }
            // Moving to another task with the keyboard already up: no keyboard news comes,
            // so lift it here if it sits under Done.
            // A task tapped high up, under the header's fade, comes down into clear view.
            .onChange(of: editingID) { _, id in
                guard id != nil else { return }
                DispatchQueue.main.async {
                    if keyboardBox.frame.height > 0 {
                        liftTypingRow(above: keyboardBox.frame.minY)
                    } else {
                        lowerTypingRow()
                    }
                }
            }
            // The keyboard arrives after the row; keep the row in view above it.
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                revealDraft(proxy)
                // The + rode up with the keyboard; now it turns into Done.
                if drafting || editingID != nil { doneShown = true }
            }
        }
    }

    /// Brings the row being typed in down out of the fade under the header, when it's up there.
    private func lowerTypingRow() {
        let row = drafting ? draftBox.frame : editingID.flatMap { finisher.frameBook.frames[$0] } ?? .zero
        guard let list = listHandle.list, row != .zero else { return }
        let drop = listBox.frame.minY + Self.topFade + 10 - row.minY
        guard drop > 0 else { return }
        let y = max(-list.adjustedContentInset.top, list.contentOffset.y - drop)
        list.setContentOffset(CGPoint(x: list.contentOffset.x, y: y), animated: true)
    }

    /// With the keyboard going, glides the list down to where it can rest without the room
    /// kept for the keyboard, then lets that room go. Dropping it at once snapped the list.
    private func settleList() {
        guard listRoom > 0 else { return }
        let room = listRoom
        if let list = listHandle.list {
            let insets = list.adjustedContentInset
            let lowest = max(-insets.top, list.contentSize.height + insets.bottom - room - list.bounds.height)
            if list.contentOffset.y > lowest {
                list.setContentOffset(CGPoint(x: list.contentOffset.x, y: lowest), animated: true)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            guard keyboardHeight == 0 else { return }
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { listRoom = 0 }
        }
    }

    /// Scrolls the list just enough that the row being typed in, new or renamed, clears Done
    /// standing over the keyboard whose top is at `top`.
    private func liftTypingRow(above top: CGFloat) {
        let row = drafting ? draftBox.frame : editingID.flatMap { finisher.frameBook.frames[$0] } ?? .zero
        guard let list = listHandle.list, row != .zero else { return }
        // The same clearance `revealDraft` asks for, so its check after the keyboard lands
        // finds nothing left to do; short of it, it scrolled again and the list jumped.
        let lift = row.maxY + Self.typingClearance - (top - Self.doneRoom)
        guard lift > 0 else { lowerTypingRow(); return }
        // UIKit's own animated scroll: animating the offset by hand laid the rows out for
        // the end before the move, blanking the list for a frame.
        var offset = list.contentOffset
        offset.y += lift
        list.setContentOffset(offset, animated: true)
    }

    /// Glides the typing row up above the keyboard and Done when it would sit under them,
    /// and leaves the list alone when it is already in clear view.
    private func revealDraft(_ proxy: ScrollViewProxy) {
        guard drafting else { return }
        let row = draftBox.frame
        var floor = listBox.frame.maxY
        if keyboardBox.frame.height > 0 { floor = min(floor, keyboardBox.frame.minY) }
        guard row == .zero || row.maxY + Self.typingClearance + Self.doneRoom > floor else { return }
        // With the keyboard up, UIKit's own scroll, as the lift above: SwiftUI's scrollTo
        // started from where it thought the list was, before the lift, so the list snapped
        // back down and went up a second time.
        if keyboardBox.frame.height > 0, row != .zero {
            liftTypingRow(above: keyboardBox.frame.minY)
        } else {
            withAnimation(.snappy) { proxy.scrollTo("draftEnd", anchor: .bottom) }
        }
    }

    /// Swiped away: it falls into the bin.
    private func remove(_ task: TaskItem) {
        finisher.remove(task, in: store, animation: reduceMotion ? nil : .snappy, flies: !reduceMotion)
    }

    /// The tasks with a ruled line under them: all but the Up Next card and the last task,
    /// and not the one being carried.
    private var ruledIDs: [UUID] {
        let count = store.tasks.count
        return displayedTasks.enumerated().compactMap { index, task in
            index > 0 && index < count - 1 && drag?.id != task.id ? task.id : nil
        }
    }

    /// A task as a row of the list.
    private func listedTask(_ task: TaskItem, index: Int) -> some View {
        let isDragged = drag?.id == task.id
        return swipeableTaskRow(task, index: index)
            // While dragging, the task's own slot shows where it will land.
            .opacity(isDragged ? 0 : 1)
            .background { if isDragged { DropPlaceholder() } }
            .swapVeiled()
            .listRowInsets(index == 0
                           ? EdgeInsets(top: 0, leading: rowInset, bottom: 14, trailing: rowInset)
                           : EdgeInsets(top: 0, leading: rowInset, bottom: 0, trailing: rowInset))
            .listRowBackground(taskRowBackground(index: index))
            .listRowSeparator(.hidden)
            .zIndex(1)
    }

    /// Every task swipes the same way: far enough left and it's deleted (`SwipeToDelete`).
    private func swipeableTaskRow(_ task: TaskItem, index: Int) -> some View {
        SwipeToDelete(enabled: drag == nil && editingID == nil && !drafting,
                      onDelete: { remove(task) }) {
            taskRow(task, index: index)
                // Where the task ends, for its ruled line (`RuledLines`). On the task itself:
                // wrapped around the row's list settings, the list dropped them.
                .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .global).maxY }) {
                    ruleBook.bottoms[task.id] = $0
                }
        }
    }

    @ViewBuilder
    private func taskRowBackground(index: Int) -> some View {
        if index == 0 && !dynamicTypeSize.isAccessibilitySize {
            GazzaTaskPortrait(pose: reaction.pose, lowerBody: true)
                .frame(width: 180)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, rowInset)
                .swapVeiled()
        } else {
            Color.clear
        }
    }

    private func moveTasks(_ from: IndexSet, _ to: Int) {
        store.move(fromOffsets: from, toOffset: to)
        finisher.gazza.respond(to: .reordered, open: store.tasks.count, done: store.filedToday.count)
    }

    /// How many tasks stand above the typing row: all of them, unless Return on a task
    /// opened the row right under it.
    private var draftSplit: Int {
        let tasks = displayedTasks
        guard drafting, let draftAfter, let i = tasks.firstIndex(where: { $0.id == draftAfter }) else { return tasks.count }
        return i + 1
    }

    private func taskRow(_ task: TaskItem, index: Int) -> some View {
        TaskRow(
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
            onRemove: { remove(task) },
            focus: $focusedTask,
            handingOver: $handingOver,
            tapeHeld: drag != nil,
            onReturn: { openDraft(after: task.id) },
            onBackspaceEmpty: { removeCleared(task) }
        )
        .accessibilityAction(named: "Move to Up Next") {
            guard let from = store.tasks.firstIndex(where: { $0.id == task.id }), from > 0 else { return }
            withAnimation(.snappy) { store.move(fromOffsets: IndexSet(integer: from), toOffset: 0) }
            finisher.gazza.respond(to: .reordered, open: store.tasks.count, done: store.filedToday.count)
        }
    }

    // MARK: Reordering

    /// The tasks in the order shown: during a drag, the dragged task sits at its drop position.
    private var displayedTasks: [TaskItem] {
        guard let drag, let i = store.tasks.firstIndex(where: { $0.id == drag.id }) else { return store.tasks }
        var tasks = store.tasks
        let moving = tasks.remove(at: i)
        tasks.insert(moving, at: min(drag.to, tasks.count))
        return tasks
    }

    /// Hold a task, then drag it. A quick swipe still scrolls the list or turns the page.
    private func reorderPress(_ phase: TaskReorderPress.Phase, _ carry: TaskReorderPress.Carry) {
        switch phase {
        case .began: liftTask(at: carry.point, scroll: carry.scroll)
        case .moved: trackDrag(carry)
        case .ended: finishDrag()
        }
    }

    /// The task under the finger that can be lifted; none on Gazza or the add row.
    private func liftableIndex(at point: CGPoint) -> Int? {
        guard drag == nil, editingID == nil, !drafting, listBox.frame.contains(point) else { return nil }
        // The rows' frames on screen, which TaskRow keeps for the finishing flight.
        let frames = finisher.frameBook.frames
        guard let index = store.tasks.firstIndex(where: { frames[$0.id]?.contains(point) == true }),
              !finisher.striking.contains(store.tasks[index].id),
              let row = frames[store.tasks[index].id] else { return nil }
        // Holding the circle finishes the task; only the rest of the row picks it up.
        guard point.x > row.minX + RowMetrics.checkCentre + 24 else { return nil }
        return index
    }

    private func liftTask(at point: CGPoint, scroll: CGFloat) {
        guard let from = liftableIndex(at: point),
              let lifted = finisher.frameBook.frames[store.tasks[from].id] else { return }
        dragStartY = point.y
        dragPointY = point.y
        dragScroll = scroll
        drag = RowDrag(id: store.tasks[from].id, from: from,
                       frames: Self.stackedFrames(of: store.tasks, measured: finisher.frameBook.frames,
                                                  lining: from, upWith: lifted),
                       stackTop: scroll)
        if hapticsOn { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    }

    /// Every task's frame on screen as the list lays them out, lined up on the lifted row.
    /// Built from the rows' heights rather than their last places on screen: a row scrolled
    /// out of sight stops reporting where it is, and the list can scroll to it mid-drag.
    static func stackedFrames(of tasks: [TaskItem], measured: [UUID: CGRect],
                              lining index: Int, upWith lifted: CGRect) -> [UUID: CGRect] {
        var tops: [CGFloat] = []
        var heights: [CGFloat] = []
        var y: CGFloat = 0
        for (i, task) in tasks.enumerated() {
            // Up Next is a card at least 102pt tall, with 14pt under it.
            let height = i == 0 ? max(measured[task.id]?.height ?? 0, 102) : (measured[task.id]?.height ?? 45)
            tops.append(y)
            heights.append(height)
            y += height + (i == 0 ? 14 : 0)
        }
        let shift = lifted.minY - tops[index]
        var frames: [UUID: CGRect] = [:]
        for (i, task) in tasks.enumerated() {
            frames[task.id] = CGRect(x: lifted.minX, y: tops[i] + shift, width: lifted.width, height: heights[i])
        }
        return frames
    }

    private func trackDrag(_ carry: TaskReorderPress.Carry) {
        guard var current = drag, !current.settling else { return }
        // The way through the list: the aim's own movement plus however far the list has
        // scrolled under it since the lift.
        let moved = current.track(carry.aimY - dragStartY + carry.scroll - current.stackTop,
                                  order: store.tasks.map(\.id))
        dragPointY = carry.point.y
        dragScroll = carry.scroll
        if moved {
            if hapticsOn { UISelectionFeedbackGenerator().selectionChanged() }
            withAnimation(.snappy(duration: 0.2)) { drag = current }
        } else {
            drag = current
        }
    }

    /// Settle the lifted task into the placeholder, then commit the move.
    private func finishDrag() {
        guard var current = drag, !current.settling else { return }
        // The placeholder's frame on screen now: it's in view, by the finger.
        current.settle(into: finisher.frameBook.frames[current.id], stackTop: dragScroll)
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

    /// The carried task, following the finger. Over the top slot it grows into the Up Next
    /// card, to show where it will land.
    @ViewBuilder
    private var liftedRow: some View {
        if let drag, let task = store.tasks.first(where: { $0.id == drag.id }),
           let start = drag.frames[drag.id] {
            // Centred on the finger, so it grows and shrinks about the middle; kept
            // inside the list.
            let listFrame = listBox.frame
            // Over the top slot it's as tall as the Up Next card.
            let card = store.tasks.first.flatMap { drag.frames[$0.id]?.height } ?? start.height
            let half = (drag.to == 0 ? max(start.height, card) : start.height) / 2
            // Under the finger; once let go, gliding into its slot.
            let middle = drag.settling ? drag.centre(stackTop: dragScroll) : start.midY + dragPointY - dragStartY
            let y = min(max(middle, listFrame.minY + half), listFrame.maxY - half)
            LiftedSlip(upNext: drag.to == 0, width: start.width, scale: 1.02) { upNext in
                TaskRow(task: task, isFirst: upNext, isStruck: false, frameBook: FrameBook(),
                        editingID: .constant(nil), onComplete: {}, onRename: { _ in }, lifted: true)
            }
                .position(x: start.midX - listFrame.minX, y: y - listFrame.minY)
                .allowsHitTesting(false)
                .transition(.identity)
        }
    }

    private func emptyWorkbench(_ size: CGSize) -> some View {
        WorkbenchState(cleared: false, completedCount: 0, reaction: reaction) {
            withAnimation(.snappy) { page = .completed }
        }
    }

    private func cleared(_ size: CGSize) -> some View {
        WorkbenchState(cleared: true, completedCount: store.filedToday.count, reaction: reaction) {
            withAnimation(.snappy) { page = .completed }
        }
    }

    // MARK: Adding

    /// The row the + adds at the end of the list: an empty task waiting for its title. Return
    /// keeps it for the next one; leaving it empty takes it away again. In an empty list the
    /// first task will be Up Next, so the row is the Up Next card, with Gazza perched on it.
    /// It stays the same view either way, so the field keeps the keyboard when the card's
    /// task is added and the row below takes over.
    private var draftRow: some View {
        let card = store.tasks.isEmpty
        return HStack(spacing: 0) {
            SketchCheck(size: card ? 30 : 20)
                .opacity(0.4)
                .frame(width: 44, height: 44)
                .padding(.leading, RowMetrics.checkCentre - 22)
            VStack(alignment: .leading, spacing: 8) {
                if card { UpNextLabel() }
                draftField(card: card)
            }
            .padding(.leading, card ? 6 : 4)
        }
        .padding(.trailing, card ? 18 : 0)
        // As the Up Next card pads its task, so the words stay put as the task is saved.
        .padding(.top, card ? 17 : 0)
        .padding(.bottom, card ? 22 : 0)
        .frame(minHeight: card ? 102 : 45)
        .notebookCard(shown: card, tapeRoll: card ? TapeRoll.draft : nil)
        .transition(.opacity)
    }

    private func draftField(card: Bool) -> some View {
        let size: CGFloat = card ? 24 : 17
        // Scaled like Theme.text, so the words don't change size when the row becomes a task.
        let base = UIFont(name: Theme.avenirName(card ? .semibold : .medium), size: size) ?? .systemFont(ofSize: size)
        let font = UIFontMetrics(forTextStyle: .body).scaledFont(for: base)
        return AddTaskField(placeholder: "New task", font: font,
                            onClose: { committed in endDraft(animated: !committed) },
                            onBackspaceEmpty: editTaskAboveDraft) { title in
            // The typed row becomes the task where it stands, and a fresh empty row takes
            // its place underneath: no animation, so nothing seems to slide or fade.
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                if let task = store.add(title, after: draftAfter) {
                    // Added under a task: the next one goes under this one.
                    if draftAfter != nil { draftAfter = task.id }
                    lastAddedID = task.id
                    finisher.gazza.respond(to: .added, open: store.tasks.count, done: store.filedToday.count)
                }
            }
        }
        .frame(minHeight: 30)
    }

    /// Typing began or ended. Done waits for the keyboard (`keyboardDidShowNotification`)
    /// unless it is already up, as when Return opens the next row; with no on-screen keyboard
    /// (a hardware one) it comes a moment later anyway.
    private func showDone(_ typing: Bool) {
        guard typing else { doneShown = false; return }
        if keyboardHeight > 0 { doneShown = true; return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            if (drafting || editingID != nil) && keyboardHeight == 0 { doneShown = true }
        }
    }

    private func startDraft() {
        if hapticsOn { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        // Room for the keyboard before it comes. Made only once it had risen, the room
        // reached the list after the lift had begun, and the list snapped back to the top.
        if keyboardHeight == 0 {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { listRoom = max(listRoom, Self.doneRoom + lastKeyboardHeight) }
        }
        draftNumber += 1
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8)) {
            drafting = true
        }
        finisher.gazza.respond(to: .drafting, open: store.tasks.count, done: store.filedToday.count)
    }

    /// Takes the typing row away. When its text has just become a task, it goes at once:
    /// the task stands where the row was, and fading the row would look like the task leaving.
    private func endDraft(animated: Bool = true, keepsReaction: Bool = false) {
        guard drafting else { return }
        var transaction = Transaction(animation: animated && !reduceMotion ? .snappy : nil)
        transaction.disablesAnimations = !animated
        withTransaction(transaction) {
            drafting = false
            draftAfter = nil
        }
        // No on-screen keyboard came (a hardware one): the room made for it goes again.
        if keyboardHeight == 0 { settleList() }
        // Nothing was added after all: Gazza's "more?!" has nothing left to be about.
        // Not when the list emptied by finishing: his applause stays.
        if store.tasks.isEmpty && !keepsReaction && !finishingLast.on { finisher.gazza.settle() }
    }

    /// Return while renaming a task: a new task row opens right under it, as a new line does
    /// in a note. The rename field keeps the keyboard until the new row takes it.
    private func openDraft(after id: UUID) {
        guard !drafting else { return }
        draftAfter = id
        startDraft()
    }

    /// Backspace on the empty typing row: back to the task above it, to carry on with that
    /// one. The row closes itself as its field hands over the keyboard.
    private func editTaskAboveDraft() {
        guard let target = draftAfter ?? displayedTasks.last?.id else { return }
        editingID = target
        focusedTask = target
    }

    /// Backspace on a task whose title has been cleared: it goes, and the task above (or,
    /// for the first, the one below) takes the keyboard, as an empty line does in a note.
    private func removeCleared(_ task: TaskItem) {
        guard let i = store.tasks.firstIndex(where: { $0.id == task.id }) else { return }
        let target = i > 0 ? store.tasks[i - 1].id : (i + 1 < store.tasks.count ? store.tasks[i + 1].id : nil)
        if let target {
            // The emptied field stays until the other one has the keyboard, so it never drops.
            handingOver = task.id
            editingID = target
            focusedTask = target
        } else {
            editingID = nil
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            finisher.remove(task, in: store, animation: reduceMotion ? nil : .snappy)
            if handingOver == task.id { handingOver = nil }
        }
    }

    /// Done: puts the keyboard away. A renamed task keeps its new title; a task being added
    /// keeps what's typed and its row closes, as tapping away does.
    private func endTyping() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    // MARK: Finishing

    private func complete(_ task: TaskItem) {
        if editingID == task.id { editingID = nil }
        finisher.complete(task, in: store, reduceMotion: reduceMotion)
    }
}

/// A switch read in the same moment it is set, which `@State` alone doesn't promise.
@MainActor
final class Flag {
    var on = false
}

/// Where each task row ends, on screen. Only `RuledLines` reads it, so scrolling redraws
/// the lines and nothing else. Entries stay when a row goes: only listed tasks get a line,
/// and a row brought back by Undo reports again (clearing on disappear raced that report).
@MainActor @Observable
final class RuleBook {
    var bottoms: [UUID: CGFloat] = [:]
}

/// The pencil rules under the tasks, placed by height alone.
private struct RuledLines: View {
    let book: RuleBook
    let ids: [UUID]
    let leading: CGFloat
    let trailing: CGFloat

    var body: some View {
        GeometryReader { geo in
            let width = max(0, geo.size.width - leading - trailing)
            let top = geo.frame(in: .global).minY
            ForEach(ids, id: \.self) { id in
                if let bottom = book.bottoms[id] {
                    SketchRule(opacity: 0.61)
                        .frame(width: width)
                        .position(x: leading + width / 2, y: bottom - top - 0.5)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
