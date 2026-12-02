import SwiftUI
import UIKit

/// Today, laid out after the Finito sketches: the wordmark and today's tray, Gazza's portrait
/// behind the Up Next card, the open tasks, and the big + over the corner. Today's tray is the
/// page to the left: swipe right to see it.
struct TodayView: View {
    @Environment(FinitoStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var textSize
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true

    @State private var finisher = Finisher()
    @State private var editingID: UUID?
    @State private var lastAddedID: UUID?

    @State private var showSettings = false
    /// A past day opened from today's tray.
    @State private var openDay: ArchiveDay?
    @State private var showAllDays = false
    /// A new task being typed in the row the + adds at the end of the list.
    @State private var drafting = false
    /// 0 is today's tray, 1 is Today. Screenshots can start on the tray with -FinitoShowTray.
    @State private var page = ProcessInfo.processInfo.arguments.contains("-FinitoShowTray") ? 0 : 1

    private let inset: CGFloat = 23

    private var showingToday: Bool {
        scenePhase == .active && page == 1 && !showSettings && openDay == nil && !showAllDays
    }

    /// Ten or more open: Gazza is overwhelmed.
    private var isCrowded: Bool { store.tasks.count >= TodayHero.crowd }

    var body: some View {
        NavigationStack {
            TabView(selection: $page) {
                TodayTrayView(onToday: { withAnimation(.snappy) { page = 1 } },
                               onOpenDay: { openDay = $0 },
                               onOpenAllDays: { showAllDays = true })
                    .ignoresSafeArea(.container, edges: .bottom)
                    .tag(0)
                todayPage
                    .ignoresSafeArea(.container, edges: .bottom)
                    .tag(1)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .background { SketchPaper().ignoresSafeArea() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $openDay) { ArchiveDayView(day: $0) }
            .navigationDestination(isPresented: $showAllDays) { AllDaysView() }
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
            TrayButton(done: finisher.doneShown(in: store), landings: finisher.landings, frame: finisher.trayFrame) {
                withAnimation(.snappy) { page = 0 }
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

    /// Gazza stays while adding or editing, so nothing jumps; the list scrolls to the field.
    private var showHero: Bool { !textSize.isAccessibilitySize }

    /// The space above Gazza: whatever the content leaves of the height, less the room kept
    /// for the + at the bottom. Worked out from the rows' heights rather than measured, so it
    /// can't feed back into the layout. Zero once the list is longer than the screen.
    private func topSpace(_ size: CGSize) -> CGFloat {
        let hero = showHero ? TodayHero.rowHeight(width: size.width, crowded: isCrowded) : 8
        let upNext: CGFloat = store.tasks.isEmpty ? 0 : 102 + 9
        let rows = CGFloat(max(0, store.tasks.count - 1)) * 45 + (drafting ? 45 : 0)
        return max(0, (size.height - 90 - hero - upNext - rows).rounded())
    }

    private func taskList(_ size: CGSize) -> some View {
        ScrollViewReader { proxy in
            List {
                // Space above Gazza, so a short list sits at the bottom within reach of a thumb.
                Color.clear
                    .frame(height: topSpace(size))
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .accessibilityHidden(true)
                if showHero {
                    TodayHero(width: size.width, crowded: isCrowded)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                ForEach(Array(store.tasks.enumerated()), id: \.element.id) { index, task in
                    taskRow(task, index: index, heroBehind: showHero && !isCrowded ? (size.width, inset) : nil)
                        .listRowInsets(index == 0
                                       ? EdgeInsets(top: showHero ? 0 : 8, leading: inset, bottom: 9, trailing: inset)
                                       : EdgeInsets(top: 0, leading: inset, bottom: 0, trailing: inset))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                withAnimation { store.delete(task.id) }
                            } label: {
                                Text("Remove")
                            }
                            .tint(Theme.accent)
                        }
                }
                .onMove { from, to in store.move(fromOffsets: from, toOffset: to) }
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

    private func taskRow(_ task: TaskItem, index: Int,
                         heroBehind: (width: CGFloat, inset: CGFloat)? = nil) -> some View {
        TaskRow(
            task: task,
            isFirst: index == 0,
            isStruck: finisher.striking.contains(task.id),
            frameBook: finisher.frameBook,
            editingID: $editingID,
            onComplete: { complete(task) },
            onRename: { store.rename(task.id, to: $0) },
            showsDivider: index > 0 && index < store.tasks.count - 1,
            heroBehind: index == 0 ? heroBehind : nil
        )
    }

    private func emptyWorkbench(_ size: CGSize) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)
            Image(decorative: "GazzaSceptical")
                .resizable()
                .scaledToFit()
                .frame(width: size.width - 50, height: min(302, size.height * 0.48))
            Text("A clear workbench.")
                .font(Theme.text(34, .heavy))
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .padding(.top, 33)
                .accessibilityIdentifier("workbenchStatus")
            Text("Add a task to get started.")
                .font(Theme.text(18))
                .foregroundStyle(Theme.faded)
                .padding(.top, 14)
            Spacer(minLength: 12)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, inset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// List cleared: Gazza's moment with "All done!" under it, the group centred on the page.
    private func cleared(_ size: CGSize) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)
            GazzaMoment(kind: .cleared, width: size.width, height: size.height - 150, inset: inset,
                        celebrationID: finisher.celebration.clearID)
            Text("All done!")
                .font(Theme.text(31, .heavy))
                .foregroundStyle(Theme.ink)
                .padding(.top, 20)
                .accessibilityIdentifier("workbenchStatus")
            Text("A new day tomorrow.")
                .font(Theme.hand(21))
                .foregroundStyle(Theme.faded)
                .padding(.top, 8)
            Spacer(minLength: 12)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                    if let task = store.add(title) { lastAddedID = task.id }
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
