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
    /// The tasks planned for later, in a sheet.
    @State var showLater = false
    /// The focus timer, over everything.
    @State var showFocus = false
    @AppStorage(SettingsKey.understandPhrases) var understandsPhrases = true
    @AppStorage(SettingsKey.suggestUpNext) var suggestsUpNext = false
    @AppStorage(SettingsKey.meetingPrep) var prepsMeetings = false
    /// Bumped when a prep offer is answered, so the next meeting is looked at.
    @State var prepAnswers = 0
    /// The time Up Next suggestions are worked out for, moved on each minute.
    @State var hintClock = Date()
    /// `hasSidebar`, held through a blip: as the Duo opens or shuts, the screen can report
    /// its new size before its new insets, and for a moment there's no column. Trash and
    /// Settings would be pushed or covered over the book then, and stay so once it's back.
    @State var columnSettled = false
    /// The book the pages turn in, where the column turns pages.
    @State var turner = PageTurner()
    /// A task being added with the + away from Today, in a field over the keyboard.
    @State var quickAdding = false
    /// The spine and page edges, away while the pages are pictured for a turn.
    @State var edgesHidden = false
    /// The page the edges still show while a page turns away from it.
    @State var edgesFrom: Int? = nil
    /// The page whose edges show while a turn is being pictured: the new page is already in
    /// place underneath, but nothing has moved yet, so the edges stay as they were.
    @State var edgesPinned: Int? = nil
    /// Counts the pages nudging the column, which swells a little at each.
    @State var columnKnocks = 0
    /// The page the column's circle is on. It follows the page with its own animation: the
    /// page itself changes at once, under the curl.
    @State var ringPlace: ColumnPlace = Launch.has(.showCompleted) ? .completed : .today
    /// Where each of the column's controls is, for the circle to go round.
    @State var ringSlots: [ColumnPlace: CGRect] = [:]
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
    /// Something is typed in the new task's row, so it shows the Plan/Repeat icon.
    @State var draftTyped = false
    /// That icon was tapped: once the typed task is added, its Plan/Repeat sheet opens.
    @State var plansDraft = false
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
    /// Across, too: opened up, a carried task can cross the fold.
    @State var dragStartX: CGFloat = 0
    /// Whether the held task has moved yet: until it does, its menu stays open.
    @State var dragMoved = false
    /// The held task's menu, open from the hold until a choice, a tap elsewhere or a drag.
    @State var heldMenu: HeldMenu?
    /// Another task held while a menu was open: the press began on the menu's backdrop, which
    /// stays until it ends, or the drag would lose its finger.
    @State var pressedThroughMenu = false
    @State var dragPointX: CGFloat = 0
    /// The left page, opened up: a task let go over it is finished.
    @State var donePageBox = FrameBox()
    @State var overDonePage = false
    /// A finished task being carried back from the left page.
    @State var doneFrames = FrameBook()
    @State var carriedDone: CarriedDone?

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
    /// The screen's width, which decides whether the controls get a column of their own.
    @State var screenWidth: CGFloat = 0
    /// Room above the header. Where the status bar runs down the side instead (the Duo),
    /// the top inset is nil and the wordmark would sit against the screen's edge.
    var topRoom: CGFloat { max(screenInsets.top, pageTopRoom) }

    var showingToday: Bool {
        scenePhase == .active && page == .today && !showSettings && openDay == nil && !showAllDays && !showTrash
    }

    /// A live local reaction, or a quiet pose for the current workload.
    var reaction: GazzaReaction {
        finisher.reaction(in: store, drafting: drafting)
    }

    var body: some View {
        NavigationStack {
            HStack(spacing: 0) {
                if hasSidebar {
                    // With the controls in a column of their own (the Duo, open or shut) the column
                    // turns the pages, Trash and Settings among them, like a book's, or a finger
                    // does from a page's outer edge. (The pager, its side under the status column,
                    // stayed on Today when the page was set in code.)
                    ZStack {
                        switch columnPlace {
                        case .settings: framed(SettingsView(foldX: isSpread ? pageFold : nil, inBook: true))
                        case .trash: framed(TrashView(foldX: isSpread ? pageFold : nil, binTurnsBack: true))
                        case .completed, .history: framedCompletedPage
                        case .today: framedTodayPage
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // Opened up, the pages start past the cover down the left edge.
                    .padding(.leading, leftCover)
                    .clipped()
                    .ignoresSafeArea([.container, .keyboard], edges: .vertical)
                } else {
                    TabView(selection: $page) {
                        framedTodayPage.tag(Page.today)
                        framedCompletedPage.tag(Page.completed)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    // The pages can only reach the screen's bottom edge if the pager does. It fills the
                    // screen top to bottom (extended at the bottom alone, it centres its pages and lifts
                    // them), and each page gets the safe area back above. Sideways it keeps the safe
                    // area: some screens hold a bar down one edge (the Duo's outer screen), and a pager
                    // reaching under it lays its pages out of step with the swipe. Nor does it shrink
                    // for the keyboard: the Today page makes room for that itself.
                    .ignoresSafeArea([.container, .keyboard], edges: .vertical)
                }
                if hasSidebar && !sidebarInStatusColumn { sidebar() }
            }
            .background {
                GeometryReader { screen in
                    Color.clear
                        .onAppear { screenInsets = screen.safeAreaInsets; screenWidth = screen.size.width }
                        .onChange(of: screen.safeAreaInsets) { _, insets in screenInsets = insets }
                        .onChange(of: screen.size.width) { _, width in screenWidth = width }
                }
                .ignoresSafeArea(.keyboard)
            }
            // A carried task holds the list and the pages still.
            .scrollDisabled(drag != nil)
            .background { SketchPaper().ignoresSafeArea() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $openDay) { ArchiveDayView(day: $0) }
            .navigationDestination(isPresented: $showAllDays) { AllDaysView() }
            // A quick look in the bin: it slides up from the bottom, where the bin is. Where the
            // column turns pages, Trash and Settings are pages of the book instead.
            .sheet(isPresented: pushesTrash) { TrashView(inSheet: true) }
        }
        // The page curl lies over the pages, under the column.
        .overlay { if hasSidebar { paperGrain } }
        .overlay { if hasSidebar { bookSpine } }
        .overlay { if hasSidebar { pageCurl } }
        .overlay { if hasSidebar { bookMarks } }
        .overlay { if hasSidebar && quickAdding { quickAddCard } }
        .overlay(alignment: .trailing) { if hasSidebar && sidebarInStatusColumn && !columnOnGlass { columnCover() } }
        .overlay(alignment: .leading) { if leftCover > 0 { leadingCover() } }
        // Over the whole stack, so the column stays on Trash and the earlier days too.
        .overlay(alignment: .trailing) {
            if hasSidebar && sidebarInStatusColumn { statusColumnControls() }
        }
        .gazzaSettles(finisher.gazza)
        .overlay { FlightLayer(finisher: finisher, store: store).ignoresSafeArea() }
        .overlay { carriedFinishedSlip }
        .overlay { heldMenuOverlay }
        // Over the book's own layers (grain, spine, curl), which would otherwise catch it: a
        // finished task dragged across from the left page comes back; text dropped from
        // another app (iPad, side by side) becomes a task. Only on Today's side of the fold.
        .dropDestination(for: String.self) { items, point in
            guard showingToday, !(isSpread && point.x < pageFold + screenInsets.leading) else { return false }
            return takeDrop(items)
        }
        .finishing(finisher, store: store, showingToday: showingToday)
        .fullScreenCover(isPresented: coversWithSettings) { SettingsView() }
        .sheet(item: $repeatTarget) { RepeatSheet(taskID: $0.id) }
        .sheet(isPresented: $showLater) { LaterSheet() }
        .fullScreenCover(isPresented: $showFocus) {
            FocusView(timer: .shared, onHide: { showFocus = false }, onFinished: finishFocused)
                .background { SketchPaper().ignoresSafeArea() }
        }
        .endsFocusWhenGone(store)
        .askStopRepeating($stopRepeatAsk, store: store)
        .onChange(of: columnPlace) { _, place in moveRing(to: place) }
        .onChange(of: hasSidebar, initial: true) { _, column in
            guard !column else { columnSettled = true; return }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(400))
                if !hasSidebar { columnSettled = false }
            }
        }
        .onChange(of: handingOver) { _, leaving in settleHandOver(of: leaving) }
        .onChange(of: scenePhase) { _, phase in if phase == .active { store.refreshDay() } }
        .upNextHintClock($hintClock, on: suggestsUpNext || prepsMeetings)
        // The Action button (or a shortcut) asked for a new task.
        .onChange(of: QuickAddRequest.shared.number, initial: true) { _, _ in quickAddFromOutside() }
        // Away from Today the list isn't there to hear the keyboard: Done and the field from
        // the + ride on it all the same.
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) {
            if hasSidebar && columnPlace != .today { keyboardWillChange($0) }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            if hasSidebar && columnPlace != .today { keyboardWillHide() }
        }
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
                UIAccessibility.post(notification: .announcement, argument: String(localized: "All done"))
            }
        }
    }

    // Each page fills the screen and places itself with the measured insets; the pager's own
    // safe area is ignored, as it isn't passed on reliably.
    var framedTodayPage: some View {
        todayPage
            .padding(.top, topRoom)
            .background { PagerEdgesStayPut() }
            // The keyboard too: shrinking the page for it at once cut the list off above the
            // keyboard while it was still rising. Done and the list make room for it themselves,
            // in step with it.
            .ignoresSafeArea([.container, .keyboard], edges: .vertical)
    }

    var framedCompletedPage: some View {
        CompletedTasksView(onToday: { turn(to: .today) },
                           onOpenDay: { openDay = $0 },
                           onOpenAllDays: { showAllDays = true },
                           foldX: isSpread ? pageFold : nil, sunTurnsBack: hasSidebar)
            .environment(\.pageTopIsSet, true)
            .safeAreaPadding(.bottom, screenInsets.bottom)
            .padding(.top, topRoom)
            .ignoresSafeArea(.container, edges: .vertical)
    }

    /// Trash and Settings as pages of the book, placed as Completed is.
    func framed(_ page: some View) -> some View {
        page
            .environment(\.pageTopIsSet, true)
            .safeAreaPadding(.bottom, screenInsets.bottom)
            .padding(.top, topRoom)
            .ignoresSafeArea(.container, edges: .vertical)
    }

    var pushesTrash: Binding<Bool> {
        Binding(get: { showTrash && !columnSettled }, set: { showTrash = $0 })
    }

    var coversWithSettings: Binding<Bool> {
        Binding(get: { showSettings && !columnSettled }, set: { showSettings = $0 })
    }

    var todayPage: some View {
        VStack(spacing: 0) {
            header
            HStack(spacing: 0) {
                if isSpread {
                    GazzaPage(reaction: reaction, scene: gazzaScene, inset: inset, isDropTarget: overDonePage,
                              doneFrames: doneFrames, carriedID: carriedDone?.item.id,
                              onTapGazza: { finisher.gazza.anotherLine() })
                        .modifier(TaskReorderPress.Attach(canBegin: { finishedItem(at: $0) != nil }, onPress: carryFinished))
                        .frame(width: pageFold)
                        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { donePageBox.frame = $0 }
                }
                GeometryReader { _ in
                    content()
                        .overlay(alignment: .bottomLeading) {
                            if !hasSidebar {
                                // The trash, across from the +, centred on its line. Away while typing:
                                // the keyboard has the bottom of the page then.
                                TrashButton(count: finisher.trashShown(in: store), bounce: finisher.binLandings) { showTrash = true }
                                    .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { finisher.trashFrame.frame = $0 }
                                    // Mirrors the + across the page, centred on its line.
                                    .padding(.leading, 22)
                                    .padding(.bottom, screenInsets.bottom + 5)
                                    .opacity(drafting || editingID != nil ? 0 : 1)
                                    .allowsHitTesting(!(drafting || editingID != nil))
                                    .accessibilityHidden(drafting || editingID != nil)
                                    .animation(.easeOut(duration: 0.15), value: drafting || editingID != nil)
                            }
                        }
                        .overlay(alignment: .bottom) {
                            // Between the trash and the +, while anything waits for later.
                            if !store.later.isEmpty && !(drafting || editingID != nil) {
                                LaterLink(count: store.later.count) { showLater = true }
                                    .padding(.bottom, screenInsets.bottom + (hasSidebar ? 14 : 10))
                                    .transition(.opacity)
                            }
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if !hasSidebar {
                                // + while browsing; Done while typing, just above the keyboard. The page
                                // runs under the home indicator, so the button stands clear of it.
                                plusDone()
                                    .padding(.trailing, 22)
                                    // Resting on the home indicator's line, or 14 above the keyboard.
                                    .padding(.bottom, keyboardUp ? keyboardRise + 14 : screenInsets.bottom)
                            }
                        }
                }
                .overlay(alignment: .top) {
                    UndoSlip(finisher: finisher, store: store, inset: inset, hidden: drafting || editingID != nil)
                }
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
            // With a sidebar these sit at its foot instead.
            if !hasSidebar {
                    CompletedButton(done: finisher.doneShown(in: store), landings: finisher.landings, frame: finisher.completedFrame) {
                        turn(to: .completed)
                    }
                    .frame(width: 44, height: 44)
                    .padding(.trailing, 14)
                    settingsButton()
                        .padding(.trailing, -11)
            }
        }
        .frame(height: 52)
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
