import SwiftUI
import UIKit

/// Today: compact Gazza overture, a taped paper Up Next card, and the original task controls.
struct TodayView: View {
    @Environment(FinitoStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true

    @State private var finisher = Finisher()
    @State private var editingID: UUID?
    @State private var lastAddedID: UUID?

    @State private var showSettings = false
    /// A past day opened from completed tasks.
    @State private var openDay: ArchiveDay?
    @State private var showAllDays = false
    /// A new task being typed in the row the + adds at the end of the list.
    @State private var drafting = false
    /// Today first, completed tasks to its right. Screenshots can start on completed work with
    /// -FinitoShowCompleted.
    private enum Page: Hashable { case today, completed }
    @State private var page: Page = (ProcessInfo.processInfo.arguments.contains("-FinitoShowCompleted") || ProcessInfo.processInfo.arguments.contains("-FinitoShowTray")) ? .completed : .today

    private let inset: CGFloat = 23

    private var showingToday: Bool {
        scenePhase == .active && page == .today && !showSettings && openDay == nil && !showAllDays
    }

    /// A live local reaction, or a quiet pose for the current workload.
    private var reaction: GazzaReaction {
        finisher.gazza.reaction ?? .resting(open: store.tasks.count, completed: store.filedToday.count)
    }

    var body: some View {
        NavigationStack {
            TabView(selection: $page) {
                todayPage
                    .ignoresSafeArea(.container, edges: .bottom)
                    .tag(Page.today)
                CompletedTasksView(onToday: { withAnimation(.snappy) { page = .today } },
                                   onOpenDay: { openDay = $0 },
                                   onOpenAllDays: { showAllDays = true })
                    .ignoresSafeArea(.container, edges: .bottom)
                    .tag(Page.completed)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .background { SketchPaper().ignoresSafeArea() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $openDay) { ArchiveDayView(day: $0) }
            .navigationDestination(isPresented: $showAllDays) { AllDaysView() }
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
            }
            .overlay(alignment: .top) {
                UndoSlip(finisher: finisher, store: store, inset: inset, hidden: drafting || editingID != nil)
            }
            .overlay(alignment: .bottomTrailing) {
                if !drafting && editingID == nil {
                    FloatingPlusButton(action: startDraft)
                        .padding(.trailing, 22)
                        .padding(.bottom, 14)
                        .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if editingID != nil { editDoneBar }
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
            if finisher.flights.isEmpty {
                if finisher.isCleared(store) { cleared(size) } else { emptyWorkbench(size) }
            } else {
                Color.clear
            }
        } else {
            taskList(size)
                // Out quickly so it doesn't overlap Gazza's entrance; back in with a gentle rise.
                .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 14)),
                                        removal: .opacity.animation(.easeOut(duration: 0.1))))
        }
    }

    private func taskList(_ size: CGSize) -> some View {
        ScrollViewReader { proxy in
            List {
                TodayOverture(reaction: reaction, openCount: store.tasks.count)
                    .padding(.horizontal, inset)
                    .padding(.bottom, -6)
                    .zIndex(reaction.pose == .overwhelmed ? 1 : 0)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                ForEach(Array(store.tasks.enumerated()), id: \.element.id) { index, task in
                    taskRow(task, index: index)
                        .listRowInsets(index == 0
                                       ? EdgeInsets(top: 0, leading: inset, bottom: 14, trailing: inset)
                                       : EdgeInsets(top: 0, leading: inset, bottom: 0, trailing: inset))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                withAnimation { store.delete(task.id) }
                                finisher.gazza.respond(to: .removed, open: store.tasks.count)
                            } label: {
                                Text("Remove")
                            }
                            .tint(Theme.accent)
                        }
                }
                .onMove { from, to in
                    store.move(fromOffsets: from, toOffset: to)
                    finisher.gazza.respond(to: .reordered, open: store.tasks.count)
                }
                if drafting {
                    draftRow
                        .id("draft")
                        .listRowInsets(EdgeInsets(top: store.tasks.isEmpty ? 8 : 0, leading: inset, bottom: 0, trailing: inset))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .environment(\.defaultMinListRowHeight, 0)
            .contentMargins(.bottom, 90, for: .scrollContent)
            .onChange(of: lastAddedID) { _, _ in
                // Instantly, so adding doesn't set the rows sliding.
                proxy.scrollTo("draft", anchor: .bottom)
            }
            .onChange(of: drafting) { _, on in
                guard on else { return }
                withAnimation(.snappy) { proxy.scrollTo("draft", anchor: .bottom) }
            }
            // The keyboard arrives after the row; keep the row in view above it.
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                guard drafting else { return }
                withAnimation(.snappy) { proxy.scrollTo("draft", anchor: .bottom) }
            }
        }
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
                    finisher.gazza.respond(to: .edited, open: store.tasks.count)
                }
            },
            showsDivider: index > 0 && index < store.tasks.count - 1
        )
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
    /// keeps it for the next one; leaving it empty takes it away again.
    private var draftRow: some View {
        HStack(spacing: 0) {
            SketchCheck(size: 20)
                .opacity(0.4)
                .frame(width: 44, height: 44)
                .padding(.leading, RowMetrics.checkCentre - 22)
            AddTaskField(placeholder: "New task", onClose: { committed in endDraft(animated: !committed) }) { title in
                // The typed row becomes the task where it stands, and a fresh empty row takes
                // its place underneath: no animation, so nothing seems to slide or fade.
                var still = Transaction()
                still.disablesAnimations = true
                withTransaction(still) {
                    if let task = store.add(title) {
                        lastAddedID = task.id
                        finisher.gazza.respond(to: .added, open: store.tasks.count)
                    }
                }
            }
            .frame(minHeight: 30)
            .padding(.leading, 4)
        }
        .frame(minHeight: 45)
        .transition(.opacity)
    }

    private func startDraft() {
        if hapticsOn { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8)) {
            drafting = true
        }
    }

    /// Takes the typing row away. When its text has just become a task, it goes at once:
    /// the task stands where the row was, and fading the row would look like the task leaving.
    private func endDraft(animated: Bool = true) {
        guard drafting else { return }
        var transaction = Transaction(animation: animated && !reduceMotion ? .snappy : nil)
        transaction.disablesAnimations = !animated
        withTransaction(transaction) { drafting = false }
    }

    /// While a task is being edited: the keyboard's "Done", as in the sketch.
    private var editDoneBar: some View {
        HStack {
            Spacer()
            Button("Done") {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
            .font(Theme.text(17, .bold))
            .foregroundStyle(Theme.accent)
        }
        .padding(.horizontal, inset + 8)
        .padding(.vertical, 12)
    }

    // MARK: Finishing

    private func complete(_ task: TaskItem) {
        if editingID == task.id { editingID = nil }
        finisher.complete(task, in: store, reduceMotion: reduceMotion)
    }
}
