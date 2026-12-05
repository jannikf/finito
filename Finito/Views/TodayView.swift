import SwiftUI
import UIKit

/// Today: compact Gazza overture, a taped paper Up Next card, and the original task controls.
struct TodayView: View {
    @Environment(FinitoStore.self) var store
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @Environment(\.scenePhase) var scenePhase
    @AppStorage(SettingsKey.haptics) var hapticsOn = true

    @State var finisher = Finisher()
    @State var editingID: UUID?
    /// The corner button shows Done: once typing has begun and the keyboard has landed.
    @State var doneShown = false
    @FocusState var focusedTask: UUID?
    @State var handingOver: UUID?
    /// Drives Done's place, so it rides up and down with the keyboard.
    @State var keyboardUp = false
    /// Set while the typing row closes because the last task was just finished.
    @State var finishingLast = Flag()
    /// Room under the list's last row for Done and the keyboard, which the list runs on
    /// under. It goes only once the list has glided back down after the keyboard.
    @State var listRoom: CGFloat = 0
    /// The on-screen keyboard's height the last time it came up (a typical one to begin with),
    /// so + can make room for it before it arrives.
    @State var lastKeyboardHeight: CGFloat = 336
    @State var keyboardHeight: CGFloat = 0
    /// The same, eased along with the keyboard, for Done riding on it.
    @State var keyboardRise: CGFloat = 0
    @State var listHandle = ListHandle()
    @State var lastAddedID: UUID?

    @State var showSettings = false
    /// A past day opened from completed tasks.
    @State var openDay: ArchiveDay?
    @State var showAllDays = false
    @State var showTrash = false
    /// The task whose repeat is being chosen.
    @State var repeatTarget: RepeatTarget?
    /// A repeating task was just deleted: ask whether its repeat stops too.
    @State var stopRepeatAsk: Recurrence?
    /// A new task being typed in the row the + adds at the end of the list.
    @State var drafting = false
    /// Counts the times the + opened a typing row. Each one is a new row, so a quick + after
    /// closing one doesn't bring back the old field as it fades, which wouldn't take the keyboard.
    @State var draftNumber = 0
    /// The task the typing row stands under; nil puts it at the end of the list.
    @State var draftAfter: UUID?
    /// Today first, completed tasks to its right. Screenshots can start on completed work with
    /// -FinitoShowCompleted.
    enum Page: Hashable { case today, completed }
    @State var page: Page = Launch.has(.showCompleted) ? .completed : .today

    /// Where the list sits on screen: the lifted slip is drawn over it. Kept out of view
    /// state, so turning the page doesn't redraw Today on every frame.
    @State var listBox = FrameBox()
    @State var ruleBook = RuleBook()
    /// Where the typing row and the keyboard are on screen, so the list scrolls only when
    /// the row would end up under them. Kept out of view state, like `listBox`.
    @State var draftBox = FrameBox()
    @State var keyboardBox = FrameBox()
    @State var drag: RowDrag?
    /// Where the finger was when the task lifted, and where it is now, on screen.
    @State var dragStartY: CGFloat = 0
    @State var dragPointY: CGFloat = 0
    /// How far the list is scrolled now, while a task is carried; it scrolls by itself near
    /// its edges. The drag's `stackTop` is how far it was scrolled at the lift.
    @State var dragScroll: CGFloat = 0

    let inset: CGFloat = 23
    /// The list's own side margin. The rows' insets are that much less, so the tasks sit
    /// where they did, while the swipe's Delete button, which iOS puts at the row's very
    /// edge, stands in from the screen's edge.
    static let listEdge: CGFloat = 12
    var rowInset: CGFloat { inset - Self.listEdge }
    /// Done's height and the gap under it, kept clear of whatever is being typed.
    static let doneRoom: CGFloat = 76
    /// Room kept between the row being typed in and Done above the keyboard.
    static let typingClearance: CGFloat = 12
    /// How far above the screen's bottom edge the tasks start fading into the paper.
    static let bottomFade: CGFloat = 56
    /// How far below the header the tasks fade in as they scroll up from under it.
    static let topFade: CGFloat = 28
    /// The screen's safe area (status bar, home indicator; not the keyboard), measured
    /// outside the pager, which doesn't pass it on to its pages reliably.
    @State var screenInsets = EdgeInsets()

    var showingToday: Bool {
        scenePhase == .active && page == .today && !showSettings && openDay == nil && !showAllDays && !showTrash
    }

    /// A live local reaction, or a quiet pose for the current workload.
    var reaction: GazzaReaction {
        finisher.reaction(in: store, drafting: drafting)
    }

    var body: some View {
        NavigationStack {
            TabView(selection: $page) {
                // Each page fills the screen and places itself with the measured insets; the
                // pager's own safe area is ignored, as it isn't passed on reliably.
                todayPage
                    .padding(.top, screenInsets.top)
                    .background { PagerEdgesStayPut() }
                    // The keyboard too: shrinking the page for it at once cut the list off
                    // above the keyboard while it was still rising. Done and the list make
                    // room for it themselves, in step with it.
                    .ignoresSafeArea([.container, .keyboard])
                    .tag(Page.today)
                CompletedTasksView(onToday: { withAnimation(.snappy) { page = .today } },
                                   onOpenDay: { openDay = $0 },
                                   onOpenAllDays: { showAllDays = true })
                    .safeAreaPadding(.bottom, screenInsets.bottom)
                    .padding(.top, screenInsets.top)
                    .ignoresSafeArea(.container)
                    .tag(Page.completed)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            // The pages can only reach the screen's bottom edge if the pager does. It fills the
            // whole screen (extended at the bottom alone, it centres its pages and lifts them),
            // and each page gets the safe area back above. Nor does it shrink for the keyboard:
            // the Today page makes room for that itself.
            .ignoresSafeArea([.container, .keyboard])
            .background {
                GeometryReader { screen in
                    Color.clear.onAppear { screenInsets = screen.safeAreaInsets }
                        .onChange(of: screen.safeAreaInsets) { _, insets in screenInsets = insets }
                }
                .ignoresSafeArea(.keyboard)
            }
            // A carried task holds the list and the pages still.
            .scrollDisabled(drag != nil)
            .background { SketchPaper().ignoresSafeArea() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $openDay) { ArchiveDayView(day: $0) }
            .navigationDestination(isPresented: $showAllDays) { AllDaysView() }
            .navigationDestination(isPresented: $showTrash) { TrashView() }
        }
        .gazzaSettles(finisher.gazza)
        .overlay { FlightLayer(finisher: finisher, store: store).ignoresSafeArea() }
        .finishing(finisher, store: store, showingToday: showingToday)
        .fullScreenCover(isPresented: $showSettings) { SettingsView() }
        .sheet(item: $repeatTarget) { RepeatSheet(taskID: $0.id) }
        .askStopRepeating($stopRepeatAsk, store: store)
        .onChange(of: handingOver) { _, leaving in settleHandOver(of: leaving) }
        .onChange(of: scenePhase) { _, phase in if phase == .active { store.refreshDay() } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            store.refreshDay()
        }
        .onChange(of: store.tasks.isEmpty) { _, empty in
            // The last task finished with the typing row still up: the row would hold the
            // list (and Gazza's overture) up instead of the cleared workbench. Closing the
            // field is as tapping away: anything typed is kept.
            // The keyboard goes first, while the list that follows it is still here to hear.
            guard empty && drafting else { return }
            finishingLast.on = true
            endTyping()
            finishingLast.on = false
            endDraft(keepsReaction: true)
        }
        .onChange(of: finisher.isCleared(store)) { _, closed in
            if closed {
                UIAccessibility.post(notification: .announcement, argument: "All done")
            }
        }
    }

    var todayPage: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { _ in
                content()
                    .overlay(alignment: .bottomLeading) {
                        // The trash, across from the +, centred on its line. Away while typing:
                        // the keyboard has the bottom of the page then.
                        TrashButton(count: finisher.trashShown(in: store), bounce: finisher.binLandings) { showTrash = true }
                            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { finisher.trashFrame.frame = $0 }
                            // Mirrors the + across the page, centred on its line.
                            .padding(.leading, 22)
                            .padding(.bottom, screenInsets.bottom + 5)
                            .opacity(drafting || editingID != nil ? 0 : 1)
                            .allowsHitTesting(!(drafting || editingID != nil))
                            .animation(.easeOut(duration: 0.15), value: drafting || editingID != nil)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        // + while browsing; Done while typing, just above the keyboard. The page
                        // runs under the home indicator, so the button stands clear of it.
                        PlusDoneButton(isTyping: drafting || editingID != nil, isDone: doneShown,
                                       onAdd: startDraft, onDone: endTyping)
                            .onChange(of: drafting || editingID != nil) { _, typing in showDone(typing) }
                            .padding(.trailing, 22)
                            // Resting on the home indicator's line, or 14 above the keyboard.
                            .padding(.bottom, keyboardUp ? keyboardRise + 14 : screenInsets.bottom)
                    }
            }
            .overlay(alignment: .top) {
                UndoSlip(finisher: finisher, store: store, inset: inset, hidden: drafting || editingID != nil)
            }
        }
        .background { SketchPaper().ignoresSafeArea() }
    }

    /// The old field stays while the keyboard moves to the new one, and goes when it loses
    /// the keyboard. If the new field didn't get the keyboard (it can miss while its row is
    /// still being drawn), both would stay open: shortly after, the new one is given the
    /// keyboard, and the old one closes either way, so only one field is ever left open.
    func settleHandOver(of old: UUID?) {
        guard let old else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            guard handingOver == old else { return }
            if let current = editingID, focusedTask != current { focusedTask = current }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                if handingOver == old { handingOver = nil }
            }
        }
    }

    // MARK: Header

    var header: some View {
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
    func content() -> some View {
        if store.tasks.isEmpty && !drafting {
            Group {
                if finisher.flights.isEmpty {
                    if finisher.isCleared(store) { cleared() } else { emptyWorkbench() }
                } else {
                    Color.clear
                }
            }
            .transition(TodaySwap.swap)
        } else {
            taskList()
                .transition(TodaySwap.swap)
        }
    }
}

/// A switch read in the same moment it is set, which `@State` alone doesn't promise.
@MainActor
final class Flag {
    var on = false
}
