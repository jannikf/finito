import SwiftUI
import UIKit

// Where the controls have a column of their own (the Duo), Today, Completed, Trash and
// Settings are pages of one book, turned with UIKit's own page curl, the one Books uses:
// by the column, or by a finger taking a page by its outer edge. On the Duo opened up the
// spine is the fold, and the book lies open on a spread; shut, a single page turns at its
// left edge.
//
// The pages themselves stay the live SwiftUI ones. Only while a page turns does the curl lie
// over them, turning pictures: the page as it was, and the page it opens on, which is put
// in place underneath and pictured before anything is drawn.

/// Where TodayView finds the book once it's made.
@MainActor
final class PageTurner {
    var book: PageBook?
}

extension TodayView {
    /// The book's pages, front to back. An earlier day opened from Completed counts as Completed.
    /// In the column's order, top to bottom: Trash is the last page.
    static let book: [ColumnPlace] = [.today, .completed, .settings, .trash]

    func bookIndex(_ place: ColumnPlace) -> Int {
        Self.book.firstIndex(of: place == .history ? .completed : place) ?? 0
    }

    /// The page under Settings: where closing it turns back to.
    var placeUnderSettings: ColumnPlace {
        showTrash ? .trash : page == .completed ? .completed : .today
    }

    /// Shows a page at once, with no animation of its own.
    func show(_ target: ColumnPlace) {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            openDay = nil
            showAllDays = false
            switch target {
            case .today, .completed, .history:
                showSettings = false
                showTrash = false
                page = target == .today ? .today : .completed
            case .trash:
                showSettings = false
                showTrash = true
            case .settings:
                showSettings = true
            }
        }
        // The whole page changed: VoiceOver starts again at its top.
        AccessibilityNotification.ScreenChanged(nil).post()
    }

    /// Turns to a page: in the book where the column holds the controls; elsewhere it's the
    /// pager's own slide.
    func turn(to target: ColumnPlace) {
        guard target != columnPlace else { return }
        guard hasSidebar else {
            if target == .completed || target == .today {
                withAnimation(.snappy) { page = target == .completed ? .completed : .today }
            }
            return
        }
        let from = bookIndex(columnPlace), to = bookIndex(target)
        // A page still turning: this one turns once it has landed (the last asked for wins).
        if !reduceMotion, let book = turner.book, book.turning {
            book.queued = { turn(to: target) }
            return
        }
        guard !reduceMotion, from != to, let book = turner.book else { show(target); return }
        // The circle sets off at the tap; the page turns once it's pictured.
        moveRing(to: target)
        edgesPinned = from
        if !book.turn(from: from, to: to) { edgesPinned = nil; show(target) }
    }

    /// The curl, over the pages. It lets every touch through to them, but for the pages'
    /// outer edges, where a finger can take hold of a page and turn it.
    var pageCurl: some View {
        PageCurl(turner: turner, spread: isSpread, pageCount: Self.book.count,
                 column: sidebarInStatusColumn && !columnOnGlass ? screenInsets.trailing : 0,
                 controls: sidebarInStatusColumn ? screenInsets.trailing : 0,
                 leadingCover: leftCover,
                 grainSpan: columnOnGlass
                     ? (screenInsets.leading + leftCover, screenWidth - leftCover + screenInsets.trailing) : nil,
                 // Opened up, the left-hand edges lie where the left page begins.
                 edgeStrip: isSpread
                     ? (screenInsets.leading + leftCover, PageStack.width(Self.book.count - 1) + 4) : nil,
                 canGrab: { !(drafting || editingID != nil || quickAdding) && drag == nil },
                 current: { bookIndex(columnPlace) },
                 show: { show(Self.book[$0]) },
                 knocked: {
                     // A page leaving or landing against the column nudges it up.
                     columnKnocks += 1
                     if hapticsOn { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.6) }
                 },
                 turningChanged: { from in
                     // The page moves, or the turn is off: the edges follow the pages again.
                     edgesPinned = nil
                     // The page edges take the new page's count as the page lands.
                     edgesFrom = from
                 },
                 hideEdges: { hidden in
                     var still = Transaction()
                     still.disablesAnimations = true
                     withTransaction(still) { edgesHidden = hidden }
                 })
            .id(isSpread)
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

/// The book's view: UIKit's page view controller, curling pages.
private struct PageCurl: UIViewRepresentable {
    let turner: PageTurner
    let spread: Bool
    let pageCount: Int
    /// The status column's width down the right edge, which isn't part of the pages.
    let column: CGFloat
    /// The status column's width, where its controls are, over the pages or not.
    let controls: CGFloat
    /// The cover showing down the left edge, past the left page, opened up.
    let leadingCover: CGFloat
    /// Where the paper's grain lies across the screen (its left edge and width), where the
    /// pages run on under the column's glass.
    let grainSpan: (x: CGFloat, width: CGFloat)?
    /// Where the left-hand page edges lie across the screen (their left edge and widest).
    let edgeStrip: (x: CGFloat, width: CGFloat)?
    let canGrab: () -> Bool
    let current: () -> Int
    let show: (Int) -> Void
    let knocked: () -> Void
    let turningChanged: (Int?) -> Void
    let hideEdges: (Bool) -> Void

    func makeUIView(context: Context) -> BookView {
        let book = PageBook(spread: spread)
        turner.book = book
        configure(book)
        return BookView(book: book)
    }

    func updateUIView(_ view: BookView, context: Context) {
        configure(view.book)
    }

    private func configure(_ book: PageBook) {
        book.count = pageCount
        book.column = column
        book.controls = controls
        book.leadingCover = leadingCover
        book.grainSpan = grainSpan
        book.edgeStrip = edgeStrip
        book.canGrab = canGrab
        book.current = current
        book.show = show
        book.hideEdges = hideEdges
        book.turningChanged = turningChanged
        book.knocked = knocked
    }
}

/// Holds the page view controller's view, and lets touches through to the live pages under
/// it but for the outer edges, where a page is taken hold of; while a page turns it keeps
/// them all.
final class BookView: UIView {
    let book: PageBook
    /// How far in from the left edge, and from the right edge of the pages, a finger takes
    /// hold of a page.
    static let grip: CGFloat = 34

    init(book: PageBook) {
        self.book = book
        super.init(frame: .zero)
        backgroundColor = .clear
        // The book ends where the column begins: nothing turns over the column, which stays
        // put. The spine is still the fold, so the book itself is as wide as the screen.
        clip.clipsToBounds = true
        clip.backgroundColor = .clear
        addSubview(clip)
        if let pages = book.controller.view {
            pages.backgroundColor = .clear
            clip.addSubview(pages)
        }
        book.host = self
        // A finger coming down at an edge: the pages are pictured then, before it moves.
        let press = UILongPressGestureRecognizer(target: book, action: #selector(PageBook.pressed(_:)))
        press.minimumPressDuration = 0
        press.cancelsTouchesInView = false
        press.delaysTouchesEnded = false
        press.delegate = book
        addGestureRecognizer(press)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private let clip = UIView()

    override func layoutSubviews() {
        super.layoutSubviews()
        let cover = book.leadingCover
        clip.frame = CGRect(x: cover, y: 0, width: max(0, bounds.width - book.column - cover), height: bounds.height)
        book.controller.view.frame = book.leafArea(in: bounds).offsetBy(dx: -cover, dy: 0)
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if book.turning { return super.hitTest(point, with: event) }
        let pagesRight = bounds.width - book.column
        let pagesLeft = book.leadingCover
        let atEdge = (point.x >= pagesLeft && point.x < pagesLeft + Self.grip)
            || (point.x > pagesRight - Self.grip && point.x <= pagesRight)
        return atEdge && book.canGrab() ? super.hitTest(point, with: event) : nil
    }
}

/// UIKit's page curl, turning pictures of the pages. Between turns its leaves are clear,
/// and the live pages show through.
@MainActor
final class PageBook: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate,
                      UIGestureRecognizerDelegate {
    let controller: UIPageViewController
    let spread: Bool
    weak var host: UIView?
    var count = 4
    var column: CGFloat = 0 {
        didSet { if column != oldValue { host?.setNeedsLayout() } }
    }
    /// The status column's controls, down the right edge: never held still for a turn, so
    /// the circle can slide on meanwhile.
    var controls: CGFloat = 0
    /// The cover past the left page, opened up: no more part of the pages than the column.
    var leadingCover: CGFloat = 0 {
        didSet { if leadingCover != oldValue { host?.setNeedsLayout() } }
    }
    /// Where the grain lies, for the bare paper pictured under the column's glass.
    var grainSpan: (x: CGFloat, width: CGFloat)? {
        didSet { if grainSpan?.x != oldValue?.x || grainSpan?.width != oldValue?.width { warmBarePaper() } }
    }
    /// Where the left-hand page edges lie, opened up: pictured as bare paper too.
    var edgeStrip: (x: CGFloat, width: CGFloat)?
    /// That paper, drawn once for a screen of one size and look.
    private var bare: (key: String, image: UIImage)?
    var canGrab: () -> Bool = { true }
    var current: () -> Int = { 0 }
    var show: (Int) -> Void = { _ in }
    /// Takes the page edges away while the pages are pictured: they belong to
    /// the book, not the page, and on the back of a turning leaf would read as more pages.
    var hideEdges: (Bool) -> Void = { _ in }
    /// A page has begun turning (from the page given) or landed (nil): the side it lands on
    /// gains its edge only then, or a page's edge would show before it got there.
    var turningChanged: (Int?) -> Void = { _ in }
    /// A page knocks the column: lifting off its edge, turning forward, or landing against
    /// it, turning back (or falling back there, let go).
    var knocked: () -> Void = {}
    private(set) var turning = false
    /// A page asked for while one was turning: turned to once that one has landed, rather
    /// than cut to at once.
    var queued: (() -> Void)?
    /// Counts the column's turns, started and finished, so a late word about one doesn't end the next.
    private var turns = 0
    /// The page has started to move under the finger (or the column's turn is under way).
    private var moving = false
    /// The pictured pages of the turn under way: where it started, and where it goes.
    private var leaves: [Int: [Leaf]] = [:]
    private var from = 0
    private var to = 0
    private var ownDelegates: [ObjectIdentifier: UIGestureRecognizerDelegate] = [:]

    /// One page of a spread (or the whole page, shut), as a picture; clear between turns.
    final class Leaf: UIViewController {
        var index: Int
        /// The picture on the leaf; nil leaves it clear.
        var image: UIImage? {
            didSet { (viewIfLoaded as? UIImageView)?.image = image }
        }

        init(index: Int, image: UIImage?) {
            self.index = index
            self.image = image
            super.init(nibName: nil, bundle: nil)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func loadView() {
            let picture = UIImageView(image: image)
            picture.contentMode = .scaleToFill
            picture.backgroundColor = .clear
            view = picture
        }
    }

    init(spread: Bool) {
        self.spread = spread
        let spine: UIPageViewController.SpineLocation = spread ? .mid : .min
        controller = UIPageViewController(transitionStyle: .pageCurl, navigationOrientation: .horizontal,
                                          options: [.spineLocation: NSNumber(value: spine.rawValue)])
        super.init()
        controller.isDoubleSided = spread
        controller.dataSource = self
        controller.delegate = self
        clear()
        for recognizer in controller.gestureRecognizers {
            // Tapping a page's edge would turn it under a tap meant for the page.
            if recognizer is UITapGestureRecognizer {
                recognizer.isEnabled = false
            } else {
                if let own = recognizer.delegate { ownDelegates[ObjectIdentifier(recognizer)] = own }
                recognizer.delegate = self
            }
        }
    }

    /// Turns from one page to another, with the column. False if it can't start; should the
    /// pages fail to be pictured later on, the new page is shown without a turn.
    func turn(from: Int, to: Int) -> Bool {
        guard !turning, let held = hold(to: to) else { return false }
        turning = true
        // Where the pages are pictured with bare paper over the column's glass and the page
        // edges, there's nothing to hide first: the page as it is is pictured at the tap,
        // from what's on screen, and the turn waits only for the new page to reach it.
        if grainSpan != nil {
            let before = pictures(of: held.box, in: held.source, fresh: false)
            show(to)
            afterFrame { [weak self] in
                self?.turn(held: held, before: before, from: from, to: to)
            }
            return true
        }
        // Pictured a frame or two apart, from what has reached the screen: drawn as they are
        // changed, the pages would keep the screen waiting for each, and the column's circle,
        // sliding meanwhile, would stop and jump.
        hideEdges(true)
        afterFrames { [weak self] in
            guard let self else { return }
            let before = self.pictures(of: held.box, in: held.source, fresh: false)
            self.show(to)
            self.afterFrames { [weak self] in
                self?.turn(held: held, before: before, from: from, to: to)
            }
        }
        return true
    }

    /// The rest of a turn, once the new page is on screen: it's pictured, and the page turns.
    private func turn(held: Held, before: [UIImage], from: Int, to: Int) {
        let after = pictures(of: held.box, in: held.source, fresh: false)
        hideEdges(false)
        defer { held.still?.removeFromSuperview() }
        guard lay(before: before, after: after, from: from, to: to), let target = leaves[to] else {
            turning = false
            turningChanged(nil)
            return
        }
        curl(to: target, from: from, index: to)
    }

    /// The column's turn, once the pages are pictured and laid in place.
    private func curl(to target: [Leaf], from: Int, index to: Int) {
        moving = true
        turns += 1
        let turn = turns
        controller.setViewControllers(target, direction: to > from ? .forward : .reverse, animated: true) { [weak self] _ in
            guard let self, self.turns == turn, self.turning else { return }
            self.finish(completed: true)
        }
        // Forward, the page lifts off the column's side at once; back, it comes down against
        // it a little before the curl is over.
        if to > from {
            knocked()
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                guard let self, self.turns == turn, self.turning else { return }
                self.knocked()
            }
        }
        // UIKit's curl takes about 0.42 s and eases out, so the page has come down well before
        // UIKit says the turn is over: the edges take the new page's count as it lands.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self, self.turns == turn, self.turning else { return }
            self.turningChanged(nil)
        }
        // While a turn is under way the book keeps every touch. Should UIKit never say the
        // turn is over, the book mustn't keep them for good: the new page is already in place.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            guard let self, self.turns == turn, self.turning else { return }
            // UIKit throws on a set of leaves the wrong size for its spine, an empty one too.
            if let target = self.leaves[to], target.count == (self.spread ? 2 : 1) {
                self.controller.setViewControllers(target, direction: .forward, animated: false)
            }
            self.finish(completed: true)
        }
    }

    /// Long enough for a change to reach the screen, where a picture can be taken of it.
    private func afterFrames(_ then: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04, execute: then)
    }

    /// Two screen refreshes on: a change made now has been drawn and reached the screen by
    /// the time `then` runs, however fast the screen refreshes.
    private func afterFrame(_ then: @escaping () -> Void) {
        FrameWait.after(2, then)
    }

    /// What a turn pictures: the book's box, the view it's drawn from, and the page as it was
    /// held still over the pages meanwhile.
    private struct Held {
        let box: CGRect
        let source: UIView
        let still: UIView?
    }

    /// Holds the pages still on screen while they're pictured: the page without its edges,
    /// then the new page, mustn't show. The column isn't held: its circle is already on its
    /// way to the new page.
    private func hold(to: Int) -> Held? {
        guard let host, let window = host.window, (0..<count).contains(to) else { return nil }
        let box = host.convert(host.bounds, to: window)
        guard box.width > 0, box.height > 0 else { return nil }
        let held = CGRect(x: 0, y: 0, width: max(0, box.maxX - max(column, controls)), height: window.bounds.height)
        let still = window.resizableSnapshotView(from: held, afterScreenUpdates: false, withCapInsets: .zero)
        if let still { still.frame = held; window.addSubview(still) }
        return Held(box: box, source: window.rootViewController?.view ?? window, still: still)
    }

    /// Pictures the page as it is, puts the new page in place underneath and pictures that,
    /// then lays the first picture over it, ready to turn: all at once, for a finger that's
    /// about to pull the page.
    /// - Parameter keep: the new page stays; taken hold of by a finger, the page as it was
    ///   comes back until the page really moves.
    private func prepare(from: Int, to: Int, keep: Bool) -> Bool {
        guard let held = hold(to: to) else { return false }
        // Gone with the same screen update that brings the pictured leaves.
        defer { held.still?.removeFromSuperview() }
        hideEdges(true)
        let before = pictures(of: held.box, in: held.source, fresh: true)
        show(to)
        let after = pictures(of: held.box, in: held.source, fresh: true)
        if !keep { show(from) }
        hideEdges(false)
        return lay(before: before, after: after, from: from, to: to)
    }

    /// Puts the pictures on the leaves: the page as it was on those showing, and the new
    /// page's ready beside them.
    private func lay(before: [UIImage], after: [UIImage], from: Int, to: Int) -> Bool {
        // The leaves already showing take the pictures of the page as it was: replacing them
        // now would stop a finger's turn before it started.
        let showing = (controller.viewControllers ?? []).compactMap { $0 as? Leaf }
        guard showing.count == before.count, after.count == before.count else { return false }
        for (leaf, picture) in zip(showing, before) {
            leaf.index = from
            leaf.image = picture
        }
        leaves = [from: showing, to: after.map { Leaf(index: to, image: $0) }]
        self.from = from
        self.to = to
        turning = true
        turningChanged(from)
        return true
    }

    /// Where the leaves lie in `bounds`, the book's: the pages, between the cover and the
    /// column, so a leaf is paper to its very edge (a clear strip would turn with it, a pane
    /// of glass). Opened up the spine stays on the fold: should the cover and the column
    /// differ, the narrower side's leaf reaches under its linen, where it's clipped.
    func leafArea(in bounds: CGRect) -> CGRect {
        guard spread else {
            return CGRect(x: bounds.minX + leadingCover, y: bounds.minY,
                          width: max(0, bounds.width - column - leadingCover), height: bounds.height)
        }
        let half = max(0, max(bounds.midX - bounds.minX - leadingCover, bounds.maxX - column - bounds.midX))
        return CGRect(x: bounds.midX - half, y: bounds.minY, width: half * 2, height: bounds.height)
    }

    /// The pages in `box`: the two halves of a spread, or the one page. The status column
    /// and the cover aren't part of them: clear where they are.
    /// - Parameter fresh: drawn as the views stand now, rather than as they last reached
    ///   the screen.
    private func pictures(of box: CGRect, in source: UIView, fresh: Bool) -> [UIImage] {
        let window = source.window ?? UIWindow()
        let area = leafArea(in: box)
        let halves: [CGRect] = spread
            ? [CGRect(x: area.minX, y: area.minY, width: area.width / 2, height: area.height),
               CGRect(x: area.midX, y: area.minY, width: area.width / 2, height: area.height)]
            : [area]
        let pages = CGRect(x: box.minX + leadingCover, y: box.minY,
                           width: box.width - column - leadingCover, height: box.height)
        let paper = UIColor(Theme.paper).resolvedColor(with: window.traitCollection)
        let format = UIGraphicsImageRendererFormat(for: window.traitCollection)
        // Clear where the column is: the right page ends where the column begins, so its
        // edge, lifting, is the page's own edge.
        format.opaque = false
        // Where the pages run on under the column's glass, the paper there is pictured bare:
        // drawn in, the glass, its controls and its shadow would turn with the page, a second
        // column under the live one.
        // The pane is a little wider than the column's room, and its shadow wider still.
        let underColumn = controls > column ? controls - column + 18 : 0
        let drawn = CGRect(x: pages.minX, y: pages.minY,
                           width: max(0, pages.width - underColumn), height: pages.height)
        let strip = CGRect(x: drawn.maxX, y: pages.minY, width: pages.maxX - drawn.maxX, height: pages.height)
        let edges = edgeStrip.map { CGRect(x: $0.x, y: pages.minY, width: $0.width, height: pages.height) }
        let bare = strip.width > 0 || edges != nil ? barePaper(for: window) : nil
        // The window is drawn once, across both halves, and cut in two.
        let whole = UIGraphicsImageRenderer(bounds: area, format: format).image { context in
            context.cgContext.clip(to: pages)
            paper.setFill()
            context.fill(area)
            context.cgContext.saveGState()
            context.cgContext.clip(to: drawn)
            source.drawHierarchy(in: source.convert(source.bounds, to: window), afterScreenUpdates: fresh)
            context.cgContext.restoreGState()
            // Under the glass, and the page edges: the same paper, grain and all, without them.
            if let bare {
                for room in [strip, edges ?? .null] where !room.isEmpty {
                    context.cgContext.saveGState()
                    context.cgContext.clip(to: room)
                    bare.draw(in: window.bounds)
                    context.cgContext.restoreGState()
                }
            }
        }
        guard halves.count > 1, let picture = whole.cgImage else { return [whole] }
        let scale = whole.scale
        return halves.map { leaf in
            let cut = CGRect(x: (leaf.minX - area.minX) * scale, y: (leaf.minY - area.minY) * scale,
                             width: leaf.width * scale, height: leaf.height * scale).integral
            guard let half = picture.cropping(to: cut) else { return UIImage() }
            return UIImage(cgImage: half, scale: scale, orientation: .up)
        }
    }

    /// Draws the bare paper ahead of the first turn, a moment after the screen settles,
    /// rather than keeping that turn waiting for it.
    private func warmBarePaper() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self, !self.turning, let window = self.host?.window else { return }
            _ = self.barePaper(for: window)
        }
    }

    /// The page's paper across the whole screen, as the pages lie on it: the scan from the
    /// screen's corner, the grain where `grainSpan` puts it. Drawn the same as on screen, so
    /// the strip under the column's glass matches the paper beside it.
    private func barePaper(for window: UIWindow) -> UIImage? {
        guard let grainSpan else { return nil }
        let size = window.bounds.size
        let dark = window.traitCollection.userInterfaceStyle == .dark
        let key = "\(size.width)x\(size.height) \(grainSpan.x) \(grainSpan.width) \(dark)"
        if let bare, bare.key == key { return bare.image }
        let content = ZStack(alignment: .topLeading) {
            SketchPaper()
            PaperGrain()
                .frame(width: grainSpan.width, height: size.height)
                .offset(x: grainSpan.x)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .environment(\.colorScheme, dark ? .dark : .light)
        let renderer = ImageRenderer(content: content)
        renderer.scale = window.traitCollection.displayScale
        guard let image = renderer.uiImage else { return nil }
        bare = (key, image)
        return image
    }

    /// The turn is over: the live page shows through again. Let go too soon, the page falls
    /// back, and so does the live one under it.
    private func finish(completed: Bool) {
        // Whatever this turn left waiting is for it alone: the next turn may already be on
        // its way, its leaves still to come, by the time a timer of this one's goes off.
        turns += 1
        show(completed ? to : from)
        // A moment for the live page to be drawn before the picture over it goes.
        DispatchQueue.main.async { [weak self] in
            self?.clear()
            guard let self else { return }
            self.turning = false
            self.turningChanged(nil)
            self.moving = false
            let next = self.queued
            self.queued = nil
            next?()
        }
    }

    private func clear() {
        leaves = [:]
        let index = current()
        let blank = spread ? [Leaf(index: index, image: nil), Leaf(index: index, image: nil)]
                           : [Leaf(index: index, image: nil)]
        controller.setViewControllers(blank, direction: .forward, animated: false)
    }

    // MARK: Data source

    func pageViewController(_ pageViewController: UIPageViewController,
                            viewControllerBefore viewController: UIViewController) -> UIViewController? {
        neighbour(of: viewController, step: -1)
    }

    func pageViewController(_ pageViewController: UIPageViewController,
                            viewControllerAfter viewController: UIViewController) -> UIViewController? {
        neighbour(of: viewController, step: 1)
    }

    /// The leaf beside one: the other half of its spread, or the next spread's facing half.
    private func neighbour(of viewController: UIViewController, step: Int) -> UIViewController? {
        guard let leaf = viewController as? Leaf, let own = leaves[leaf.index] else { return nil }
        if spread, let at = own.firstIndex(where: { $0 === leaf }) {
            let other = at + step
            if own.indices.contains(other) { return own[other] }
            guard let next = leaves[leaf.index + step] else { return nil }
            return step > 0 ? next.first : next.last
        }
        return leaves[leaf.index + step]?.first
    }

    func pageViewController(_ pageViewController: UIPageViewController,
                            willTransitionTo pendingViewControllers: [UIViewController]) {
        // The page stays the open one, circle and all, until it has been turned over.
        moving = true
        // Pulled forward, the page lifts off the column's side as it starts to move.
        if to > from { knocked() }
    }

    func pageViewController(_ pageViewController: UIPageViewController, didFinishAnimating finished: Bool,
                            previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
        guard turning else { return }
        // Turned back, the page lands against the column; pulled forward and let go, it
        // falls back against it.
        if completed ? to < from : to > from { knocked() }
        finish(completed: completed)
    }

    // MARK: Taking hold of a page

    /// A finger down at the right edge will turn forward, at the left edge back: the page
    /// beside it is pictured and put in place now. Lifted without turning the page, it all
    /// goes back.
    @objc func pressed(_ press: UILongPressGestureRecognizer) {
        switch press.state {
        case .began:
            guard !turning, canGrab(), let view = controller.view else { return }
            let forward = press.location(in: view).x > view.bounds.width / 2
            let at = current()
            _ = prepare(from: at, to: at + (forward ? 1 : -1), keep: false)
        case .ended, .cancelled, .failed:
            // The curl takes a moment to start after the finger moves; give it that.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                guard let self, self.turning, !self.moving else { return }
                self.finish(completed: false)
            }
        default:
            break
        }
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        recognizer is UILongPressGestureRecognizer || other is UILongPressGestureRecognizer
    }

    /// The page turns only once it's pictured, and only pulled toward the spine.
    func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        if recognizer is UILongPressGestureRecognizer { return !turning }
        guard turning, !moving, leaves.count == 2, let pan = recognizer as? UIPanGestureRecognizer,
              let view = controller.view else { return false }
        let start = pan.location(in: view).x - pan.translation(in: view).x
        let forward = start > view.bounds.width / 2
        let pull = pan.velocity(in: view).x
        guard forward ? pull < 0 : pull > 0 else { return false }
        return ownDelegates[ObjectIdentifier(recognizer)]?.gestureRecognizerShouldBegin?(recognizer) ?? true
    }
}

// MARK: - The book's marks

extension TodayView {
    /// What makes the pages a book: the paper dipping into the spine, and the edges of the
    /// pages beneath showing at each outer edge, splayed ever so slightly. The stack is as
    /// thick as the pages left on that side. Drawn over the curl, they stay put as a leaf turns.
    /// The paper's grain: it is the page's own, so the pictures of a turning page keep it.
    var paperGrain: some View {
        PaperGrain()
            .frame(width: screenWidth - leftCover + (columnOnGlass ? screenInsets.trailing : 0))
            .offset(x: screenInsets.leading + leftCover)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .allowsHitTesting(false)
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }

    /// The paper dipping into the spine. It's the pages' own, under the curl: pictured with
    /// them, a turning leaf carries its crease along rather than passing under one.
    var bookSpine: some View {
        SpineCurve()
            .frame(width: SpineCurve.width)
            // Shut, the one page is bound at its left edge.
            .offset(x: screenInsets.leading + (isSpread ? foldX : 0) - SpineCurve.width / 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .allowsHitTesting(false)
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }

    /// The page edges: the book's, not a page's, so they lie over the curl and a turning leaf
    /// passes under them.
    var bookMarks: some View {
        // While a page turns it has left the side it lifted from but not yet reached the other:
        // each side shows the fewer of its edges before and after the turn.
        let now = edgesPinned ?? bookIndex(columnPlace)
        let was = edgesFrom ?? now
        let at = min(was, now)
        let left = screenInsets.leading
        // Under a glass column the pages, and their edges, run on to the screen's edge.
        let right = left + screenWidth + (columnOnGlass ? screenInsets.trailing : 0)
        let after = Self.book.count - 1 - max(was, now)
        return ZStack(alignment: .topLeading) {
            // Kept out of a turn's pictures by being hidden a moment. Under the glass the
            // right-hand edges are left out of the pictures anyway, and as the column isn't held
            // still for the turn, hiding them would show: there they stay.
            PageStack(trailing: true, leaves: after, cover: sidebarInStatusColumn && !columnOnGlass)
                .frame(width: PageStack.width(after))
                .offset(x: right - PageStack.width(after))
                .opacity(edgesHidden && !columnOnGlass ? 0 : 1)
            if isSpread {
                PageStack(trailing: false, leaves: at, cover: leftCover > 0)
                    .frame(width: PageStack.width(at))
                    .offset(x: left + leftCover)
                    .opacity(edgesHidden ? 0 : 1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The paper curving down into the spine: shade deepening into the gutter, and on each side
/// a little light where the page rises out of it.
private struct SpineCurve: View {
    static let width: CGFloat = 170

    var body: some View {
        ZStack {
            LinearGradient(stops: [
                .init(color: Theme.ink.opacity(0), location: 0),
                .init(color: Theme.ink.opacity(0.025), location: 0.3),
                .init(color: Theme.ink.opacity(0.06), location: 0.42),
                .init(color: Theme.ink.opacity(0.13), location: 0.485),
                .init(color: Theme.ink.opacity(0.17), location: 0.5),
                .init(color: Theme.ink.opacity(0.13), location: 0.515),
                .init(color: Theme.ink.opacity(0.06), location: 0.58),
                .init(color: Theme.ink.opacity(0.025), location: 0.7),
                .init(color: Theme.ink.opacity(0), location: 1),
            ], startPoint: .leading, endPoint: .trailing)
            LinearGradient(stops: [
                .init(color: .white.opacity(0), location: 0.14),
                .init(color: .white.opacity(0.16), location: 0.27),
                .init(color: .white.opacity(0), location: 0.38),
                .init(color: .white.opacity(0), location: 0.62),
                .init(color: .white.opacity(0.16), location: 0.73),
                .init(color: .white.opacity(0), location: 0.86),
            ], startPoint: .leading, endPoint: .trailing)
            .blendMode(.softLight)
        }
    }
}

/// The book's outer edge: the open page's edge, a little torn, and under it one ragged
/// line for each page still to come on that side, each a hair further out.
private struct PageStack: View {
    let trailing: Bool
    /// The pages beneath on this side.
    let leaves: Int
    /// The book's cover lies beyond this edge (the status column, or the cover down the left).
    var cover = false
    static let step: CGFloat = 2.6
    static let tear: CGFloat = 0.9

    static func width(_ leaves: Int) -> CGFloat { CGFloat(leaves) * step + tear * 2 + 3 }

    var body: some View {
        Canvas { ctx, box in
            let w = box.width, h = box.height
            if !trailing {
                ctx.translateBy(x: w, y: 0)
                ctx.scaleBy(x: -1, y: 1)
            }
            // Past the edges, the cover, in the pages' shadow.
            if cover {
                let all = Path(CGRect(origin: .zero, size: box))
                ctx.fill(all, with: .color(Theme.cover))
                ctx.fill(all, with: .color(Theme.ink.opacity(0.2)))
            }
            // From the deepest page up to the open one: each a little further in.
            for j in 0...leaves {
                let x = w - Self.tear - 1.5 - CGFloat(leaves - j) * 0 - CGFloat(j) * Self.step
                let edge = tornEdge(at: x, height: h, seed: UInt64(j + 1) &* 0x9E3779B97F4A7C15 ^ (trailing ? 1 : 2))
                var leaf = edge
                leaf.addLine(to: CGPoint(x: 0, y: h))
                leaf.addLine(to: .zero)
                leaf.closeSubpath()
                let depth = leaves == 0 ? 0 : 1 - Double(j) / Double(leaves)
                ctx.fill(leaf, with: .color(Theme.paper))
                ctx.fill(leaf, with: .color(Theme.ink.opacity(0.02 + 0.06 * depth)))
                ctx.stroke(edge, with: .color(Theme.ink.opacity(j == leaves ? 0.3 : 0.24)), lineWidth: j == leaves ? 0.7 : 0.55)
            }
        }
    }

    /// A deckled edge down the page: wandering a little, with now and then a small nick.
    private func tornEdge(at x: CGFloat, height h: CGFloat, seed start: UInt64) -> Path {
        var seed = start | 1
        func next() -> CGFloat {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            return CGFloat(seed % 10_000) / 10_000
        }
        var path = Path()
        var y: CGFloat = 0
        var drift: CGFloat = 0
        path.move(to: CGPoint(x: x, y: 0))
        while y < h {
            y = min(h, y + 2.5 + next() * 4)
            drift = max(-Self.tear, min(Self.tear, drift + (next() - 0.5) * 0.7))
            let nick: CGFloat = next() < 0.04 ? -(0.8 + next() * 0.8) : 0
            path.addLine(to: CGPoint(x: x + drift + nick, y: y))
        }
        return path
    }
}

/// The tooth of the paper: fine fibres and specks, scattered the same way every time, laid
/// over the paper scan the pages already wear.
private struct PaperGrain: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Canvas { ctx, box in
            var seed: UInt64 = 0x9E3779B97F4A7C15
            func next() -> CGFloat {
                seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
                return CGFloat(seed % 10_000) / 10_000
            }
            let area = box.width * box.height
            let ink = Theme.ink
            // Fibres: short, faint, mostly lying along the page.
            for _ in 0..<Int(area / 260) {
                let x = next() * box.width, y = next() * box.height
                let length = 3 + next() * 9
                let angle = (next() - 0.5) * 0.9 + (next() < 0.5 ? 0 : .pi / 2) * 0.25
                var fibre = Path()
                fibre.move(to: CGPoint(x: x, y: y))
                fibre.addQuadCurve(to: CGPoint(x: x + cos(angle) * length, y: y + sin(angle) * length),
                                   control: CGPoint(x: x + cos(angle) * length / 2 + (next() - 0.5) * 2,
                                                    y: y + sin(angle) * length / 2 + (next() - 0.5) * 2))
                ctx.stroke(fibre, with: .color(ink.opacity(0.025 + next() * 0.035)), lineWidth: 0.4 + next() * 0.4)
            }
            // Specks, dark and light.
            for _ in 0..<Int(area / 90) {
                let x = next() * box.width, y = next() * box.height
                let r = 0.25 + next() * 0.55
                let light = next() < 0.4
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)),
                         with: .color(light ? Color.white.opacity(0.10) : ink.opacity(0.03 + next() * 0.04)))
            }
        }
        .drawingGroup()
        .opacity(colorScheme == .dark ? 0.6 : 1)
    }
}

/// Runs something a number of screen refreshes from now.
@MainActor
private final class FrameWait: NSObject {
    private var left: Int
    private let then: () -> Void
    private var link: CADisplayLink?

    private init(_ frames: Int, _ then: @escaping () -> Void) {
        left = frames
        self.then = then
    }

    static func after(_ frames: Int, _ then: @escaping () -> Void) {
        let wait = FrameWait(frames, then)
        let link = CADisplayLink(target: wait, selector: #selector(tick))
        wait.link = link
        link.add(to: .main, forMode: .common)
    }

    @objc private func tick() {
        left -= 1
        guard left <= 0 else { return }
        // The link holds its target; letting go of the link lets go of this too.
        link?.invalidate()
        link = nil
        then()
    }
}
