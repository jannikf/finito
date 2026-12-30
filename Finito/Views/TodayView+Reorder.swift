import SwiftUI
import UIKit

// Hold a task, then drag it to a new place.

extension TodayView {
    // MARK: Reordering

    /// The tasks in the order shown: during a drag, the dragged task sits at its drop position.
    var displayedTasks: [TaskItem] { TodayOrder.displayed(store.tasks, during: drag) }

    /// Hold a task and it lifts with its menu open (`heldMenuOverlay`). Let go and the menu
    /// stays; move the finger and the menu goes and the task follows it to a new place. A quick
    /// swipe still scrolls the list or turns the page.
    func reorderPress(_ phase: TaskReorderPress.Phase, _ carry: TaskReorderPress.Carry) {
        switch phase {
        case .began:
            heldMenu = nil
            liftTask(at: carry.point, scroll: carry.scroll)
            dragMoved = false
            if let drag {
                withAnimation(.snappy(duration: 0.18)) { heldMenu = HeldMenu(id: drag.id, holding: true) }
            }
        case .moved:
            if !dragMoved {
                // The list scrolling by itself near an edge reports the same point: not a move.
                guard hypot(carry.point.x - dragStartX, carry.point.y - dragStartY) > Self.holdMenuSlop else { return }
                dragMoved = true
                closeHeldMenu()
            }
            trackDrag(carry)
        case .ended:
            let keepsMenu = !dragMoved && heldMenu != nil
            finishDrag()
            if keepsMenu { heldMenu?.holding = false } else { heldMenu = nil }
        }
    }

    /// The task under the finger that can be lifted; none on Gazza or the add row.
    func liftableIndex(at point: CGPoint) -> Int? {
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

    func liftTask(at point: CGPoint, scroll: CGFloat) {
        guard let from = liftableIndex(at: point),
              let lifted = finisher.frameBook.frames[store.tasks[from].id] else { return }
        dragStartY = point.y
        dragPointY = point.y
        dragStartX = point.x
        dragPointX = point.x
        overDonePage = false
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

    func trackDrag(_ carry: TaskReorderPress.Carry) {
        guard var current = drag, !current.settling else { return }
        dragPointX = carry.point.x
        // Opened up, over the left page: let go there and it's finished. The list keeps its
        // place for it meanwhile, in case it comes back.
        let overDone = isSpread && donePageBox.frame.contains(carry.point)
        if overDone != overDonePage {
            if hapticsOn { UISelectionFeedbackGenerator().selectionChanged() }
            overDonePage = overDone
        }
        if overDone {
            dragPointY = carry.point.y
            dragScroll = carry.scroll
            return
        }
        // The way through the list: the aim's own movement plus however far the list has
        // scrolled under it since the lift.
        let moved = current.track(carry.aimY - dragStartY + carry.scroll - current.stackTop,
                                  order: store.tasks.map(\.id), keepsUpNext: carry.scrollsUp)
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
    func finishDrag() {
        guard var current = drag, !current.settling else { return }
        if overDonePage, let task = store.task(current.id) {
            overDonePage = false
            var noAnimation = Transaction()
            noAnimation.disablesAnimations = true
            withTransaction(noAnimation) { drag = nil }
            complete(task)
            return
        }
        // The placeholder's frame on screen now: it's in view, by the finger.
        current.settle(into: finisher.frameBook.frames[current.id], stackTop: dragScroll)
        withAnimation(.snappy(duration: 0.18)) {
            drag = current
        } completion: {
            var noAnimation = Transaction()
            noAnimation.disablesAnimations = true
            withTransaction(noAnimation) {
                if store.commitDrop(current) { finisher.react(.reordered, in: store) }
                drag = nil
            }
        }
    }

    /// The carried task, following the finger. Over the top slot it grows into the Up Next
    /// card, to show where it will land.
    @ViewBuilder
    var liftedRow: some View {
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
            // Opened up, it goes where the finger goes, across the fold too.
            let across = isSpread && !drag.settling ? dragPointX - dragStartX : 0
            LiftedSlip(upNext: drag.to == 0, width: start.width, scale: 1.02) { upNext in
                TaskRow(task: task, isFirst: upNext, isStruck: false, frameBook: FrameBook(),
                        editingID: .constant(nil), onComplete: {}, onRename: { _ in }, lifted: true)
            }
                .rotationEffect(.degrees(overDonePage ? -3 : 0))
                .position(x: start.midX + across - listFrame.minX, y: y - listFrame.minY)
                .allowsHitTesting(false)
                .transition(.identity)
        }
    }
}

// MARK: - Carrying a finished task back

/// A finished task held on the left page, opened up, on its way back to Today.
struct CarriedDone {
    let item: FiledItem
    /// Its row on screen, and the finger, where it was lifted and now.
    let start: CGRect
    let startPoint: CGPoint
    var point: CGPoint
    /// Over Today's page: let go, it's open again.
    var overToday = false
}

extension TodayView {
    /// The finished task under the finger, outside its check (a tap there reopens it already).
    func finishedItem(at point: CGPoint) -> FiledItem? {
        guard isSpread, carriedDone == nil, drag == nil, editingID == nil, !drafting else { return nil }
        return store.filedToday.first { doneFrames.frames[$0.id]?.contains(point) == true }
    }

    func carryFinished(_ phase: TaskReorderPress.Phase, _ carry: TaskReorderPress.Carry) {
        switch phase {
        case .began:
            guard let item = finishedItem(at: carry.point), let frame = doneFrames.frames[item.id] else { return }
            carriedDone = CarriedDone(item: item, start: frame, startPoint: carry.point, point: carry.point)
            if hapticsOn { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        case .moved:
            guard var carried = carriedDone else { return }
            carried.point = carry.point
            let over = carry.point.x > donePageBox.frame.maxX
            if over != carried.overToday, hapticsOn { UISelectionFeedbackGenerator().selectionChanged() }
            carried.overToday = over
            carriedDone = carried
        case .ended:
            guard let carried = carriedDone else { return }
            if carried.overToday {
                var noAnimation = Transaction()
                noAnimation.disablesAnimations = true
                withTransaction(noAnimation) { carriedDone = nil }
                withAnimation(.snappy(duration: 0.3)) { _ = store.reopen(carried.item.id) }
                Announce.say(String(localized: "\(carried.item.title) is back on today’s list"))
                if hapticsOn { UINotificationFeedbackGenerator().notificationOccurred(.success) }
            } else {
                withAnimation(.snappy(duration: 0.2)) { carriedDone = nil }
            }
        }
    }

    /// The finished task under the finger: ticked over its own page, open again over Today's.
    @ViewBuilder
    var carriedFinishedSlip: some View {
        if let carried = carriedDone {
            GeometryReader { geo in
                let origin = geo.frame(in: .global).origin
                LiftedSlip(upNext: false, width: carried.start.width, scale: 1.02) { _ in
                    HStack(spacing: 14) {
                        SketchCheck(size: 22, done: !carried.overToday)
                        Text(carried.item.title)
                            .font(Theme.text(17, .medium))
                            .foregroundStyle(Theme.ink)
                            .strikethrough(!carried.overToday, color: Theme.ink.opacity(0.6))
                            .lineLimit(2)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: carried.start.height)
                }
                .rotationEffect(.degrees(carried.overToday ? 0 : -2))
                .position(x: carried.start.midX + carried.point.x - carried.startPoint.x - origin.x,
                          y: carried.start.midY + carried.point.y - carried.startPoint.y - origin.y)
                .animation(.snappy(duration: 0.15), value: carried.overToday)
            }
            .allowsHitTesting(false)
            .transition(.opacity)
        }
    }
}
