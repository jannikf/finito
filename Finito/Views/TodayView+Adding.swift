import SwiftUI
import UIKit

// The empty and cleared states, adding tasks with the + and Return, Backspace between
// tasks, and finishing.

extension TodayView {
    func emptyWorkbench() -> some View {
        WorkbenchState(cleared: false, completedCount: 0, reaction: reaction, withGazza: !isSpread) {
            turn(to: .completed)
        }
    }

    func cleared() -> some View {
        WorkbenchState(cleared: true, completedCount: store.filedToday.count, reaction: reaction, withGazza: !isSpread,
                       encores: store.encores, day: store.today) {
            turn(to: .completed)
        }
    }

    // MARK: Adding

    /// The row the + adds at the end of the list: an empty task waiting for its title. Return
    /// keeps it for the next one; leaving it empty takes it away again. In an empty list the
    /// first task will be Up Next, so the row is the Up Next card, with Gazza perched on it.
    /// It stays the same view either way, so the field keeps the keyboard when the card's
    /// task is added and the row below takes over.
    var draftRow: some View {
        let card = store.tasks.isEmpty
        return HStack(spacing: 0) {
            SketchCheck(size: card ? 28 : 22)
                .opacity(0.4)
                .frame(width: 44, height: 44)
                .padding(.leading, RowMetrics.checkCentre - 22)
            VStack(alignment: .leading, spacing: 6) {
                if card { UpNextLabel() }
                HStack(alignment: .center, spacing: 0) {
                    draftField(card: card)
                    draftPlanButton(card: card)
                }
            }
            .padding(.leading, card ? 6 : 4)
        }
        .padding(.trailing, card ? 18 : 0)
        // As the Up Next card pads its task, so the words stay put as the task is saved.
        .padding(.top, card ? 14 : 0)
        .padding(.bottom, card ? 19 : 0)
        .frame(minHeight: card ? 88 : 45)
        .notebookCard(shown: card, tapeRoll: card ? TapeRoll.draft : nil)
        .transition(.opacity)
    }

    /// Plan or repeat the task being typed, as a task being renamed can: the icon adds it,
    /// then opens the sheet for it. Its slot takes a hairline of height, so the row keeps the
    /// field's height, and the field the same width as the title it becomes.
    func draftPlanButton(card: Bool) -> some View {
        Color.clear
            .frame(width: TaskRow.repeatSlot - 7, height: 1)
            .overlay {
                if draftTyped {
                    Button {
                        plansDraft = true
                        // Ending the typing adds what's typed; the sheet opens for it there.
                        endTyping()
                    } label: {
                        SketchGlyph(kind: .repeats, size: card ? 22 : 19, color: Theme.ink)
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                            .offset(x: 3)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Plan or Repeat")
                    .accessibilityIdentifier("draftRepeatButton")
                }
            }
    }

    func draftField(card: Bool) -> some View {
        let size: CGFloat = card ? 23 : 18
        // Scaled like Theme.text, so the words don't change size when the row becomes a task.
        let base = UIFont(name: Theme.avenirName(card ? .semibold : .medium), size: size) ?? .systemFont(ofSize: size)
        let font = UIFontMetrics(forTextStyle: .body).scaledFont(for: base)
        return AddTaskField(placeholder: String(localized: "New task"), font: font,
                            onClose: { committed in endDraft(animated: !committed) },
                            onBackspaceEmpty: editTaskAboveDraft,
                            onTyped: { draftTyped = $0 }) { title in
            // The typed row becomes the task where it stands, and a fresh empty row takes
            // its place underneath: no animation, so nothing seems to slide or fade.
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                if let (task, phrase) = store.addTypedAsking(title, after: draftAfter, understands: understandsPhrases,
                                                             onRefined: { Announce.say($0) }) {
                    // Added under a task: the next one goes under this one.
                    if draftAfter != nil, task.plan == nil { draftAfter = task.id }
                    lastAddedID = task.id
                    finisher.react(.added, in: store)
                    // The field empties for the next one: say the task went on the list.
                    Announce.say(store.addedSentence(task, phrase))
                    if plansDraft {
                        plansDraft = false
                        DispatchQueue.main.async { openRepeat(for: task) }
                    }
                }
            }
        }
        .frame(minHeight: 30)
    }

    /// Typing began or ended. Done waits for the keyboard (`keyboardDidShowNotification`)
    /// unless it is already up, as when Return opens the next row; with no on-screen keyboard
    /// (a hardware one) it comes a moment later anyway.
    func showDone(_ typing: Bool) {
        guard typing else { doneShown = false; return }
        if keyboardHeight > 0 { doneShown = true; return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            if typing && keyboardHeight == 0 { doneShown = true }
        }
    }

    /// A new task asked for from outside the app, by the Action button or a shortcut: what
    /// the + does, from wherever the app was left. On the iPhone's own pages, Today comes
    /// forward first, so the field opens where the task will go.
    func quickAddFromOutside() {
        guard QuickAddRequest.shared.take(), !typing else { return }
        // In the book the + works on every page: the field comes up over the keyboard.
        if hasSidebar {
            if columnPlace == .today { startDraft() } else { startQuickAdd() }
            return
        }
        showSettings = false
        showTrash = false
        openDay = nil
        showAllDays = false
        guard page != .today else { startDraft(); return }
        turn(to: .today)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            if !typing { startDraft() }
        }
    }

    func startDraft() {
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
        finisher.react(.drafting, in: store)
    }

    /// Takes the typing row away. When its text has just become a task, it goes at once:
    /// the task stands where the row was, and fading the row would look like the task leaving.
    func endDraft(animated: Bool = true, keepsReaction: Bool = false) {
        guard drafting else { return }
        var transaction = Transaction(animation: animated && !reduceMotion ? .snappy : nil)
        transaction.disablesAnimations = !animated
        withTransaction(transaction) {
            drafting = false
            draftAfter = nil
        }
        draftTyped = false
        plansDraft = false
        // No on-screen keyboard came (a hardware one): the room made for it goes again.
        if keyboardHeight == 0 { settleList() }
        // Nothing was added after all: Gazza's "more?!" has nothing left to be about.
        // Not when the list emptied by finishing: his applause stays.
        if store.tasks.isEmpty && !keepsReaction && !finishingLast.on { finisher.gazza.settle() }
    }

    /// Return while renaming a task: a new task row opens right under it, as a new line does
    /// in a note. The rename field keeps the keyboard until the new row takes it.
    func openDraft(after id: UUID) {
        guard !drafting else { return }
        draftAfter = id
        startDraft()
    }

    /// Backspace on the empty typing row: back to the task above it, to carry on with that
    /// one. The row closes itself as its field hands over the keyboard.
    func editTaskAboveDraft() {
        guard let target = draftAfter ?? displayedTasks.last?.id else { return }
        editingID = target
        focusedTask = target
    }

    /// Backspace on a task whose title has been cleared: it goes, and the task above (or,
    /// for the first, the one below) takes the keyboard, as an empty line does in a note.
    func removeCleared(_ task: TaskItem) {
        guard store.task(task.id) != nil else { return }
        if let target = store.neighbour(ofRemoved: task.id) {
            // The emptied field stays until the other one has the keyboard, so it never drops.
            handingOver = task.id
            editingID = target
            focusedTask = target
        } else {
            editingID = nil
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            askStopRepeatingIfNeeded(task)
            finisher.remove(task, in: store, animation: reduceMotion ? nil : .snappy)
            if handingOver == task.id { handingOver = nil }
        }
    }

    /// Done: puts the keyboard away. A renamed task keeps its new title; a task being added
    /// keeps what's typed and its row closes, as tapping away does.
    func endTyping() {
        // Only this window's: another scene's typing is left alone.
        if let window = listHandle.list?.window {
            window.endEditing(true)
        } else {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
    }

    // MARK: Dropping

    /// A finished task carried across from the left page comes back to Today; anything else
    /// dropped here (text from another app) becomes a task.
    func takeDrop(_ items: [String]) -> Bool {
        var took = false
        for item in items {
            if let id = UUID(uuidString: item), let filed = store.filedItem(id) {
                withAnimation(.snappy(duration: 0.3)) { _ = store.reopen(filed.id) }
                Announce.say(String(localized: "\(filed.title) is back on today’s list"))
                took = true
            } else if let task = withAnimation(.snappy(duration: 0.3), { store.add(SharedTasks.title(text: item, url: nil)) }) {
                Announce.say(String(localized: "Added \(task.title)"))
                took = true
            }
        }
        if took && hapticsOn { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        return took
    }

    // MARK: Finishing

    func complete(_ task: TaskItem) {
        if editingID == task.id { editingID = nil }
        finisher.complete(task, in: store, reduceMotion: reduceMotion)
    }
}
