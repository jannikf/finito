import SwiftUI
import UIKit

// Making room for the keyboard: Done rides on it, and the row being typed in is kept in
// view above both.

extension TodayView {
    // MARK: Keyboard

    /// The keyboard's frame from a keyboard notification, in the window's coordinates, which
    /// the list's frames are in. The notification gives it in the screen's: the same on a
    /// full-screen iPhone, but not in a window that doesn't fill the screen.
    func keyboardFrame(_ note: Notification) -> (frame: CGRect, overlap: CGFloat) {
        let end = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect) ?? .zero
        guard let window = listHandle.list?.window else { return (end, end.height) }
        let frame = window.convert(end, from: window.screen.coordinateSpace)
        // How much of the window it covers: the room it takes from the bottom of the page.
        let overlap = frame.height > 0 ? max(0, window.bounds.maxY - frame.minY) : 0
        return (frame, overlap)
    }

    func keyboardWillChange(_ note: Notification) {
        let (end, overlap) = keyboardFrame(note)
        let up = overlap > 0
        keyboardBox.frame = up ? end : .zero
        // The room under the list is empty, so it changes at once; animating it fought
        // the lift below. Done rides along with the keyboard.
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            keyboardHeight = up ? overlap : 0
            if up {
                listRoom = Self.doneRoom + overlap
                lastKeyboardHeight = overlap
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

    func keyboardWillHide() {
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

    /// Brings the row being typed in down out of the fade under the header, when it's up there.
    func lowerTypingRow() {
        let row = drafting ? draftBox.frame : editingID.flatMap { finisher.frameBook.frames[$0] } ?? .zero
        guard let list = listHandle.list, row != .zero else { return }
        let drop = listBox.frame.minY + Self.topFade + 10 - row.minY
        guard drop > 0 else { return }
        let y = max(-list.adjustedContentInset.top, list.contentOffset.y - drop)
        list.setContentOffset(CGPoint(x: list.contentOffset.x, y: y), animated: true)
    }

    /// With the keyboard going, glides the list down to where it can rest without the room
    /// kept for the keyboard, then lets that room go. Dropping it at once snapped the list.
    func settleList() {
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
    func liftTypingRow(above top: CGFloat) {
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
    func revealDraft(_ proxy: ScrollViewProxy) {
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
}
