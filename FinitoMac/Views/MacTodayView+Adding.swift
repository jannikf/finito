import AppKit
import SwiftUI

// Adding tasks with the + and Return, and Backspace between tasks.

extension MacTodayView {
    // MARK: Adding

    /// The row the + adds at the end of the list: an empty task waiting for its title. Return
    /// keeps it for the next one; leaving it empty (or Esc) takes it away again.
    var draftRow: some View {
        HStack(spacing: 0) {
            SketchCheck(size: 22)
                .opacity(0.4)
                .frame(width: 28, height: 28)
                .padding(.leading, 13)
            TextField("New task", text: $draft)
                .textFieldStyle(.plain)
                .font(Theme.text(18, .medium))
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
            // Plan or repeat the task being typed: the icon adds it, then opens its choices.
            // Its slot is always kept, so the field doesn't narrow as typing starts.
            ZStack {
                if !draft.trimmingCharacters(in: .whitespaces).isEmpty {
                    RowScheduleButton(repeats: false, hasReminder: false, identifier: "draftRepeatButton") {
                        planDraft()
                    }
                }
            }
            .frame(width: 29, height: 29)
            .padding(.trailing, 12)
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

    func startDraft() {
        guard !drafting else { addFocused = true; return }
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8)) {
            drafting = true
        }
        finisher.react(.drafting, in: store)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { addFocused = true }
    }

    /// Runs `action` once the mouse button is up and the click has reached its target.
    func afterMouseUp(_ action: @escaping @MainActor () -> Void) {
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
    func endDraft(animated: Bool = true, keepsReaction: Bool = false) {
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
    func commitDraft() -> Bool {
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
            if let (task, phrase) = store.addTypedAsking(text, after: draftAfter, understands: understandsPhrases,
                                                         onRefined: { Announce.say($0) }) {
                // Mid-list, the next row opens under the task just added.
                if draftAfter != nil, task.plan == nil { draftAfter = task.id }
                lastAddedID = task.id
                Announce.say(store.addedSentence(task, phrase))
                finisher.react(.added, in: store)
            }
        }
        return true
    }

    /// The draft row's Plan/Repeat icon: adds what's typed, then opens its choices on the new
    /// task's row.
    func planDraft() {
        guard commitDraft() else { return }
        endDraft(animated: false)
        let id = lastAddedID
        DispatchQueue.main.async { repeatingID = id }
    }

    /// Return: add the task and keep a fresh row for the next one; Return on an empty row ends.
    func addTask() {
        if commitDraft() { addFocused = true } else { endDraft() }
    }

    /// Return while renaming a task: a new task row opens right under it, as a new line
    /// does in a note. A row already open elsewhere keeps what was typed in it.
    func openDraft(after id: UUID) {
        if drafting {
            commitDraft()
            endDraft(animated: false)
        }
        editingID = nil
        draftAfter = id
        startDraft()
    }

    /// Backspace on the empty typing row goes back to the task above, as in a note.
    func watchBackspace(_ on: Bool) {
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
    func editTaskAboveDraft() -> Bool {
        guard let target = draftAfter ?? displayedTasks.last?.id else { return false }
        editingID = target
        return true
    }

    /// Backspace on a task whose title has been cleared: it goes, and the task above (or,
    /// for the first, the one below) is edited, as an empty line goes in a note.
    func removeCleared(_ task: TaskItem) {
        guard store.task(task.id) != nil else { return }
        editingID = store.neighbour(ofRemoved: task.id)
        remove(task)
    }

    /// Off the list, with an Undo slip (and ⌘Z) to bring it back.
    func remove(_ task: TaskItem) {
        if let r = task.recurrenceID, let recurrence = store.recurrence(r) { stopRepeatAsk = recurrence }
        finisher.remove(task, in: store, animation: reduceMotion ? nil : .easeOut(duration: 0.18))
    }
}
