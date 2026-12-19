import SwiftUI
import UIKit

// Today's task list: the rows, their swipe to delete, Gazza under Up Next, the ruled lines,
// and the typing row among them.

extension TodayView {
    func taskList() -> some View {
        ScrollViewReader { proxy in
            List {
                TodayOverture(reaction: reaction, openCount: store.tasks.count, withGazza: !isSpread)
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
                        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) {
                            draftBox.frame = $0
                            ruleBook.bottoms[Self.draftRuleID] = $0.maxY
                        }
                        .listRowInsets(EdgeInsets(top: 0, leading: rowInset, bottom: store.tasks.isEmpty ? 14 : 0, trailing: rowInset))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    // A little room under the typing row at the end; the inset below keeps Done
                    // clear. Between tasks, or with finished tasks right under it, it takes no
                    // room, and only marks where the row ends.
                    Color.clear
                        .frame(height: split < shown.count || !store.filedToday.isEmpty ? 0 : 12)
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
                if let meeting = prepOffer {
                    MeetingPrepRow(meeting: meeting) {
                        withAnimation(.snappy) { _ = store.addPrep(for: meeting) }
                        prepAnswers += 1
                    } dismiss: {
                        MeetingPrep.answer(meeting)
                        withAnimation(.snappy) { prepAnswers += 1 }
                    }
                    .listRowInsets(EdgeInsets(top: 0, leading: rowInset, bottom: 0, trailing: rowInset))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .transition(.opacity)
                }
                doneRows()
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
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) {
                keyboardWillChange($0)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                keyboardWillHide()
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
                if typing { doneShown = true }
            }
        }
    }

    /// Today's finished tasks under the list, smaller and struck through: a tap brings one back.
    @ViewBuilder
    func doneRows() -> some View {
        let done = DoneToday.items(store)
        if !done.isEmpty {
            ForEach(done) { item in
                DoneToday.Row(item: item) { finisher.bringBack(item, in: store) }
                    // Where it ends, for its ruled line, as the tasks above have.
                    .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .global).maxY }) {
                        ruleBook.bottoms[item.id] = $0
                    }
                    .listRowInsets(EdgeInsets(top: 0, leading: rowInset, bottom: 0, trailing: rowInset))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .transition(.opacity)
            }
        }
    }

    /// Swiped away: it falls into the bin.
    func remove(_ task: TaskItem) {
        askStopRepeatingIfNeeded(task)
        finisher.remove(task, in: store, animation: reduceMotion ? nil : .snappy, flies: !reduceMotion)
    }

    /// The rows with a ruled line under them: every task but the Up Next card and the one
    /// being carried, and the finished ones under them, all but the very last row.
    var ruledIDs: [UUID] {
        let count = store.tasks.count
        let done = DoneToday.items(store)
        let tasks = displayedTasks.enumerated().compactMap { index, task in
            index > 0 && (index < count - 1 || !done.isEmpty) && drag?.id != task.id ? task.id : nil
        }
        // The typing row, at the end with finished tasks under it.
        let draft = drafting && !done.isEmpty && draftSplit >= count ? [Self.draftRuleID] : []
        return tasks + draft + done.dropLast().map(\.id)
    }

    /// The typing row's key in the rule book.
    static let draftRuleID = UUID()

    /// A task as a row of the list.
    func listedTask(_ task: TaskItem, index: Int) -> some View {
        let isDragged = drag?.id == task.id
        return swipeableTaskRow(task, index: index)
            // While dragging, the task's own slot shows where it will land.
            .opacity(isDragged ? 0 : 1)
            .background { if isDragged { DropPlaceholder() } }
            .swapVeiled()
            // The room under the Up Next card is part of the row, not its list inset: the list
            // only changes a row's insets after an animation, so when Up Next went the rows
            // slid up and then dropped by this much once the next task became the card.
            .padding(.bottom, index == 0 ? 14 : 0)
            .listRowInsets(EdgeInsets(top: 0, leading: rowInset, bottom: 0, trailing: rowInset))
            .listRowBackground(taskRowBackground(index: index))
            .listRowSeparator(.hidden)
            .zIndex(1)
    }

    /// Every task swipes the same way: far enough left and it's deleted (`SwipeToDelete`).
    func swipeableTaskRow(_ task: TaskItem, index: Int) -> some View {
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
    func taskRowBackground(index: Int) -> some View {
        if index == 0 && !dynamicTypeSize.isAccessibilitySize && !isSpread {
            GazzaTaskPortrait(pose: reaction.pose, lowerBody: true, lift: GazzaTaskPortrait.cardLift)
                .frame(width: 180)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, rowInset)
                .swapVeiled()
        } else {
            Color.clear
        }
    }

    func moveTasks(_ from: IndexSet, _ to: Int) {
        store.move(fromOffsets: from, toOffset: to)
        finisher.react(.reordered, in: store)
    }

    /// How many tasks stand above the typing row: all of them, unless Return on a task
    /// opened the row right under it.
    var draftSplit: Int {
        TodayOrder.draftSplit(in: displayedTasks, after: drafting ? draftAfter : nil)
    }

    func taskRow(_ task: TaskItem, index: Int) -> some View {
        TaskRow(
            task: task,
            isFirst: index == 0,
            isStruck: finisher.striking.contains(task.id),
            frameBook: finisher.frameBook,
            editingID: $editingID,
            onComplete: { complete(task) },
            onRename: { title in
                if store.renameReportingChange(task.id, to: title) { finisher.react(.edited, in: store) }
            },
            onRemove: { remove(task) },
            focus: $focusedTask,
            handingOver: $handingOver,
            tapeHeld: drag != nil,
            onReturn: { openDraft(after: task.id) },
            onBackspaceEmpty: { removeCleared(task) },
            repeats: store.repeatRule(for: task.id) != nil,
            // A reminder repeats the way Reminders says.
            onRepeat: { openRepeat(for: task) },
            onFocus: index == 0 ? { openFocus(on: task) } : nil,
            hint: upNextHint?.taskID == task.id ? upNextHint?.reason : nil,
            onHint: {
                endTyping()
                if withAnimation(.snappy, { store.moveToTop(task.id) }) { finisher.react(.reordered, in: store) }
                Announce.say(String(localized: "\(task.title) is up next"))
            },
            moves: voiceMoves(for: task, at: index) + planVoiceActions(for: task),
            menuOpen: heldMenu?.id == task.id
        )
    }

    /// A meeting to prep for, at the end of the list; none while typing or dragging.
    var prepOffer: MeetingPrep.Meeting? {
        _ = prepAnswers
        guard editingID == nil, !drafting, drag == nil, !store.tasks.isEmpty else { return nil }
        return MeetingPrepOffer.current(on: prepsMeetings, tasks: store.tasks + store.later, now: hintClock)
    }

    /// The task suggested for Up Next, if suggestions are on; none while typing or dragging.
    var upNextHint: UpNextAdvisor.Suggestion? {
        guard editingID == nil, !drafting, drag == nil else { return nil }
        return UpNextHints.suggestion(on: suggestsUpNext, tasks: displayedTasks, now: hintClock, calendar: store.calendar)
    }

    /// Reordering for VoiceOver, which can't drag.
    func voiceMoves(for task: TaskItem, at index: Int) -> [RowAction] {
        RowAction.moves(title: task.title, at: index, of: displayedTasks.count) {
            if withAnimation(.snappy, { store.moveToTop(task.id) }) { finisher.react(.reordered, in: store) }
        } move: { to in
            withAnimation(.snappy) { moveTasks([index], to) }
        }
    }

    /// The repeat icon while renaming: the rename is saved as the field closes, then the
    /// picker opens.
    func openRepeat(for task: TaskItem) {
        endTyping()
        repeatTarget = RepeatTarget(id: task.id)
    }

    /// The focus timer for Up Next: started if it isn't running for it yet.
    func openFocus(on task: TaskItem) {
        endTyping()
        let timer = FocusTimer.shared
        if timer.isFocusing(on: task.id) { timer.retitle(task.title) } else { timer.start(task) }
        showFocus = true
    }

    /// Finished from the focus timer: back on the list, where it's ticked off as usual.
    func finishFocused(_ id: UUID) {
        showFocus = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            if let task = store.task(id) { complete(task) }
        }
    }

    /// Deleting a repeating task asks, once it's in the bin, whether its repeat stops too.
    func askStopRepeatingIfNeeded(_ task: TaskItem) {
        guard let r = task.recurrenceID, let recurrence = store.recurrence(r) else { return }
        stopRepeatAsk = recurrence
    }
}

/// A task whose repeat is being chosen, for `.sheet(item:)`.
struct RepeatTarget: Identifiable {
    let id: UUID
}
