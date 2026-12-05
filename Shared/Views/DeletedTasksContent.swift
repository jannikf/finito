import SwiftUI

/// The recoverable bin, shared by iPhone and the Mac panel.
struct DeletedTasksContent: View {
    var compact = false
    @Environment(FinitoStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var restored = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 0) {
                    Text("Every task deserves an encore.")
                        .font(Theme.hand(compact ? 25 : 29))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .rotationEffect(.degrees(-3))
                    Image(decorative: "GazzaRescue")
                        .resizable().scaledToFit()
                        .frame(width: compact ? 170 : 195, height: compact ? 180 : 205)
                }
                .padding(.top, 8)
                .accessibilityElement(children: .combine)
                if restored {
                    Label("Restored to Today", systemImage: "checkmark")
                        .font(Theme.text(14, .semibold))
                        .foregroundStyle(Theme.ink)
                        .accessibilityIdentifier("taskRestoredStatus")
                }
                if store.deletedTasks.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No tasks in the bin")
                            .font(Theme.text(22, .bold))
                            .foregroundStyle(Theme.ink)
                        Text("Anything you delete will wait here for its second act.")
                            .font(Theme.text(15))
                            .foregroundStyle(Theme.faded)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .notebookCard(tilted: false)
                    .accessibilityIdentifier("deletedTasksEmpty")
                } else {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Deleted · \(store.deletedTasks.count)")
                            .font(Theme.text(19, .bold))
                            .foregroundStyle(Theme.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text("Restore a task to return it to Today.")
                            .font(Theme.text(14))
                            .foregroundStyle(Theme.faded)
                    }
                    VStack(spacing: 0) {
                        ForEach(store.deletedTasks) { task in
                            HStack(alignment: .center, spacing: 12) {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(task.title)
                                        .font(Theme.text(16, .medium))
                                        .foregroundStyle(Theme.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                    if let date = task.deletedAt {
                                        Text(date, format: .dateTime.day().month(.abbreviated))
                                            .font(Theme.text(12))
                                            .foregroundStyle(Theme.faded)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Button {
                                    withAnimation(reduceMotion ? nil : .snappy) {
                                        if store.restoreDeleted(task.id) != nil { restored = true }
                                    }
                                } label: {
                                    Label("Restore", systemImage: "arrow.uturn.backward")
                                        .font(Theme.text(13, .semibold))
                                        .foregroundStyle(Theme.accent)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 9)
                                        .background(Theme.accent.opacity(0.08), in: Capsule())
                                }
                                .buttonStyle(.plain)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                                .accessibilityLabel("Restore \(task.title)")
                                .accessibilityIdentifier("restore-\(task.title)")
                            }
                            .padding(.vertical, 12)
                            .overlay(alignment: .bottom) {
                                if task.id != store.deletedTasks.last?.id { SketchRule(opacity: 0.45) }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 2)
                    .notebookCard(tilted: false)
                }
            }
            .padding(.horizontal, compact ? 28 : 23)
            .padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
    }
}

/// The same enamel bin as Gazza's rescue illustration, at toolbar size.
struct DeletedTasksIcon: View {
    let isEmpty: Bool
    var body: some View {
        Image(decorative: isEmpty ? "BinEmpty" : "BinFull")
            .resizable().scaledToFit()
            .frame(width: 34, height: 34)
            .accessibilityHidden(true)
    }
}
