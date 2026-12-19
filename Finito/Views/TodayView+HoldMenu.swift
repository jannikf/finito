import SwiftUI

// Hold a task: it lifts and its menu opens. Let go and the menu stays to pick from; move the
// finger instead and the menu goes, and the lift becomes the reorder drag, as in Files or on
// the Home Screen.

/// The open menu of a held task.
struct HeldMenu: Equatable {
    let id: UUID
    /// The finger is still down: the menu waits to see whether it lets go or drags.
    var holding: Bool
    /// The choice whose own choices the menu shows instead (Postpone's days), if one is open.
    var submenu: String? = nil
}

/// One choice in a held task's menu.
struct HeldMenuItem: Identifiable {
    let name: String
    let icon: String
    var destructive = false
    /// What VoiceOver calls it, when the name alone needs its parent: "Postpone to tomorrow".
    var spoken: String? = nil
    /// Choosing it shows these instead, with a row back.
    var children: [HeldMenuItem] = []
    var perform: () -> Void = {}
    var id: String { icon }
}

extension TodayView {
    /// How far the finger moves, held, before the menu gives way to the drag.
    static let holdMenuSlop: CGFloat = 10

    /// The menu's choices for a task, as the Mac's right-click menu offers them.
    func heldMenuItems(for task: TaskItem) -> [HeldMenuItem] {
        var items = planMenuItems(for: task)
        if let index = store.tasks.firstIndex(where: { $0.id == task.id }), index > 0 {
            items.append(HeldMenuItem(name: String(localized: "Make Up Next"), icon: "arrow.up.to.line") {
                if withAnimation(.snappy, { store.moveToTop(task.id) }) { finisher.react(.reordered, in: store) }
                Announce.say(String(localized: "\(task.title) is up next"))
            })
        }
        items.append(HeldMenuItem(name: String(localized: "Delete"), icon: "trash", destructive: true) {
            remove(task)
        })
        return items
    }

    /// Planning, postponing and the shared list: in the menu, and for VoiceOver as actions.
    func planMenuItems(for task: TaskItem) -> [HeldMenuItem] {
        var items: [HeldMenuItem] = []
        // A reminder repeats the way Reminders says.
        items.append(HeldMenuItem(name: task.reminder == nil ? String(localized: "Plan or Repeat…") : String(localized: "Plan…"),
                                  icon: "calendar") {
            openRepeat(for: task)
        })
        items.append(HeldMenuItem(name: String(localized: "Postpone"), icon: "clock.arrow.circlepath",
                                  children: Postpone.allCases.map { until in
            HeldMenuItem(name: until.name, icon: until.icon, spoken: until.spoken) { postpone(task, until) }
        }))
        if store.canShare(task.id), Feature.sharedList.isOn || task.list != nil {
            let shared = task.list != nil
            items.append(HeldMenuItem(name: shared ? String(localized: "Take off the shared list") : String(localized: "Put on the shared list"),
                                      icon: shared ? "person.2.slash" : "person.2") {
                withAnimation(.snappy) { _ = store.setShared(task.id, !shared) }
                Announce.say(shared ? String(localized: "\(task.title) is off the shared list")
                                    : String(localized: "\(task.title) is on the shared list"))
            })
        }
        return items
    }

    /// The menu's planning choices for VoiceOver, which reaches them through the Actions rotor:
    /// a choice with choices of its own is each of those.
    func planVoiceActions(for task: TaskItem) -> [RowAction] {
        planMenuItems(for: task)
            .flatMap { $0.children.isEmpty ? [$0] : $0.children }
            .map { item in RowAction(name: item.spoken ?? item.name, perform: item.perform) }
    }

    /// Off Today until tomorrow or next Monday, with an Undo slip.
    func postpone(_ task: TaskItem, _ until: Postpone) {
        if editingID == task.id { endTyping() }
        finisher.postpone(task, until, in: store, animation: reduceMotion ? nil : .snappy)
    }

    func closeHeldMenu() {
        withAnimation(.easeOut(duration: 0.12)) { heldMenu = nil }
    }

    /// Holding another task while a menu is open: the menu moves to it, and it can be dragged,
    /// in the one press. The press lands on the menu's backdrop, which passes it on.
    private func pressThroughMenu(_ phase: TaskReorderPress.Phase, _ carry: TaskReorderPress.Carry) {
        if phase == .began { pressedThroughMenu = true }
        reorderPress(phase, carry)
        if phase == .ended { pressedThroughMenu = false }
    }

    /// The held task's menu, under the row (or over it, near the bottom), with the rest of the
    /// screen catching a touch: a tap or a swipe closes it, and holding another task moves the
    /// menu to that one.
    @ViewBuilder
    var heldMenuOverlay: some View {
        ZStack(alignment: .topLeading) {
            if heldMenu != nil || pressedThroughMenu {
                TaskReorderPress.Backdrop(canBegin: { liftableIndex(at: $0) != nil }, onPress: pressThroughMenu) {
                    // The finger that opened the menu doesn't count.
                    if heldMenu?.holding == false, !pressedThroughMenu { closeHeldMenu() }
                }
                .accessibilityHidden(true)
            }
            if let menu = heldMenu, let task = store.task(menu.id), let row = finisher.frameBook.frames[menu.id] {
                GeometryReader { geo in
                    let page = geo.frame(in: .global)
                    let all = heldMenuItems(for: task)
                    let open = menu.submenu.flatMap { id in all.first { $0.id == id } }
                    let rows = open.map { $0.children.count + 1 } ?? all.count
                    let width = min(260, row.width - 24)
                    let height = CGFloat(rows) * 46 + 8
                    let below = row.maxY + 8 + height < page.maxY - 24
                    let top = below ? row.maxY + 8 : max(page.minY + 8, row.minY - 8 - height)
                    menuCard(all, open: open, width: width)
                        .offset(x: row.maxX - width - page.minX - 8, y: top - page.minY)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            }
        }
        .ignoresSafeArea()
    }

    /// The menu's rows; with a choice open, its own choices under a row back.
    private func menuCard(_ items: [HeldMenuItem], open: HeldMenuItem?, width: CGFloat) -> some View {
        VStack(spacing: 0) {
            if let open {
                menuRow(HeldMenuItem(name: open.name, icon: "chevron.left"), back: true) {
                    withAnimation(.snappy(duration: 0.18)) { heldMenu?.submenu = nil }
                }
                ForEach(open.children) { item in
                    menuRule
                    menuRow(item) { closeHeldMenu(); item.perform() }
                }
            } else {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { menuRule }
                    menuRow(item) {
                        if item.children.isEmpty {
                            closeHeldMenu()
                            item.perform()
                        } else {
                            withAnimation(.snappy(duration: 0.18)) { heldMenu?.submenu = item.id }
                        }
                    }
                }
            }
        }
        .id(open?.id)
        .transition(.opacity)
        .padding(.vertical, 4)
        .frame(width: width)
        .sketchCard()
        .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
    }

    private var menuRule: some View {
        Rectangle().fill(Theme.rule).frame(height: 1).padding(.horizontal, 12)
            .accessibilityHidden(true)
    }

    private func menuRow(_ item: HeldMenuItem, back: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: back ? 6 : 12) {
                if back {
                    Image(systemName: item.icon)
                        .font(.system(size: 15, weight: .semibold))
                        .accessibilityHidden(true)
                }
                Text(item.name)
                    .font(Theme.text(17, back ? .semibold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if !back {
                    Image(systemName: item.children.isEmpty ? item.icon : "chevron.right")
                        .font(.system(size: 15, weight: .medium))
                        .frame(width: 22)
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(item.destructive ? Theme.accent : Theme.ink)
            .padding(.horizontal, 16)
            .frame(height: 45)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(back ? String(localized: "Back to the menu") : item.name)
        .accessibilityIdentifier("heldMenu.\(item.icon)")
    }
}
