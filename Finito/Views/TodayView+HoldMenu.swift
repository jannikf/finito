import SwiftUI

// Hold a task: it lifts and its menu opens. Let go and the menu stays to pick from; move the
// finger instead and the menu goes, and the lift becomes the reorder drag, as in Files or on
// the Home Screen.

/// The open menu of a held task.
struct HeldMenu: Equatable {
    let id: UUID
    /// The finger is still down: the menu waits to see whether it lets go or drags.
    var holding: Bool
}

/// One choice in a held task's menu.
struct HeldMenuItem: Identifiable {
    let name: String
    let icon: String
    var destructive = false
    let perform: () -> Void
    var id: String { name }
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

    /// Planning, a later day and the shared list: in the menu, and for VoiceOver as actions.
    func planMenuItems(for task: TaskItem) -> [HeldMenuItem] {
        var items: [HeldMenuItem] = []
        // A reminder repeats the way Reminders says.
        items.append(HeldMenuItem(name: task.reminder == nil ? String(localized: "Plan or Repeat…") : String(localized: "Plan…"),
                                  icon: "calendar") {
            openRepeat(for: task)
        })
        if Feature.laterDays.isOn {
            items.append(HeldMenuItem(name: String(localized: "Do Tomorrow"), icon: "sunrise") {
                let tomorrow = store.calendar.date(byAdding: .day, value: 1, to: store.today) ?? store.today
                let plan = TaskPlan.on(tomorrow, calendar: store.calendar)
                withAnimation(.snappy) { store.setPlan(task.id, to: plan) }
                Announce.say(String(localized: "\(task.title) moved to \(plan.label(calendar: store.calendar, today: store.today))"))
            })
        }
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

    /// The menu's planning choices for VoiceOver, which reaches them through the Actions rotor.
    func planVoiceActions(for task: TaskItem) -> [RowAction] {
        planMenuItems(for: task).map { item in RowAction(name: item.name, perform: item.perform) }
    }

    func closeHeldMenu() {
        withAnimation(.easeOut(duration: 0.12)) { heldMenu = nil }
    }

    /// The held task's menu, under the row (or over it, near the bottom), with the rest of the
    /// screen catching a tap to close it.
    @ViewBuilder
    var heldMenuOverlay: some View {
        if let menu = heldMenu, let task = store.task(menu.id), let row = finisher.frameBook.frames[menu.id] {
            GeometryReader { geo in
                let page = geo.frame(in: .global)
                let items = heldMenuItems(for: task)
                let width = min(260, row.width - 24)
                let height = CGFloat(items.count) * 46 + 8
                let below = row.maxY + 8 + height < page.maxY - 24
                let top = below ? row.maxY + 8 : max(page.minY + 8, row.minY - 8 - height)
                ZStack(alignment: .topLeading) {
                    // A tap anywhere else closes it; the finger that opened it doesn't count.
                    Color.black.opacity(0.001)
                        .contentShape(Rectangle())
                        .onTapGesture { closeHeldMenu() }
                        .allowsHitTesting(!menu.holding)
                        .accessibilityHidden(true)
                    menuCard(items, width: width)
                        .offset(x: row.maxX - width - page.minX - 8, y: top - page.minY)
                }
            }
            .ignoresSafeArea()
            .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
        }
    }

    private func menuCard(_ items: [HeldMenuItem], width: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    Rectangle().fill(Theme.rule).frame(height: 1).padding(.horizontal, 12)
                        .accessibilityHidden(true)
                }
                Button {
                    closeHeldMenu()
                    item.perform()
                } label: {
                    HStack(spacing: 12) {
                        Text(item.name)
                            .font(Theme.text(17, .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                        Image(systemName: item.icon)
                            .font(.system(size: 15, weight: .medium))
                            .frame(width: 22)
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(item.destructive ? Theme.accent : Theme.ink)
                    .padding(.horizontal, 16)
                    .frame(height: 45)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("heldMenu.\(item.icon)")
            }
        }
        .padding(.vertical, 4)
        .frame(width: width)
        .sketchCard()
        .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
    }
}
