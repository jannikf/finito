import SwiftUI

struct SketchPaper: View {
    var shade: Color = Theme.paper
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // As in the sketches: Mozzarella with the paper scan multiplied over it.
        shade.overlay {
            Image(decorative: "FinitoPaper")
                .resizable(resizingMode: .tile)
                .opacity(colorScheme == .dark ? 0.12 : 0.39)
                .blendMode(colorScheme == .dark ? .softLight : .multiply)
        }
        .accessibilityHidden(true)
    }
}

struct SketchDialogue: View {
    enum Moment {
        case cleared, crowded

        var art: String {
            switch self {
            case .cleared: "FinitoBalloonList"
            case .crowded: "FinitoBalloonTen"
            }
        }

        var label: LocalizedStringKey {
            switch self {
            case .cleared: "Magnifico. I’ll take the credit."
            case .crowded: "Ten tasks?! Have mercy!"
            }
        }

        var aspectRatio: CGFloat {
            switch self {
            case .cleared: 632.0 / 498.0
            case .crowded: 642.0 / 414.0
            }
        }
    }

    let moment: Moment
    let width: CGFloat

    var body: some View {
        Image(decorative: moment.art)
            .resizable()
            .frame(width: width, height: width / moment.aspectRatio)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(moment.label)
    }
}

/// Gazza's portrait above the list: the whole head, beak and rays in frame. His scarf and
/// chest run on behind the glass Up Next card, softly fading out at the bottom.
struct SketchHero: View {
    let width: CGFloat

    /// The drawing is 3:2 and fills a little more than the width; the frame shows almost all of it.
    static func height(for width: CGFloat) -> CGFloat { width * 1.08 / 1.5 * 0.94 }
    /// How far the Up Next card overlaps the bottom of the portrait.
    static let overlap: CGFloat = 58

    var body: some View {
        let imageWidth = width * 1.08
        let height = Self.height(for: width)
        Image(decorative: "GazzaHero")
            .resizable()
            .frame(width: imageWidth, height: imageWidth / 1.5)
            .offset(x: -width * 0.06)
            .frame(width: width, height: height, alignment: .topLeading)
            .clipped()
            .mask {
                LinearGradient(stops: [.init(color: .black, location: 0.86), .init(color: .clear, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// What sits above Up Next and scrolls away with the list: Gazza's portrait, whose scarf runs
/// on behind the glass card; or, with ten or more open tasks, Gazza begging for mercy.
struct TodayHero: View {
    let width: CGFloat
    let crowded: Bool

    /// From this many open tasks on, Gazza is overwhelmed.
    static let crowd = 10
    private static let crowdedHeight: CGFloat = 300

    /// The height the hero takes in the list. The portrait draws on below it, behind the card.
    static func rowHeight(width: CGFloat, crowded: Bool) -> CGFloat {
        crowded ? crowdedHeight + 10 : SketchHero.height(for: width) + 4 - SketchHero.overlap
    }

    var body: some View {
        ZStack(alignment: .top) {
            if crowded {
                GazzaMoment(kind: .crowded, width: width, height: Self.crowdedHeight)
                    .transition(.opacity)
            } else {
                SketchHero(width: width)
                    .padding(.top, 4)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: crowded)
        .frame(width: width, height: Self.rowHeight(width: width, crowded: crowded), alignment: .top)
    }
}

/// Gazza's portrait as seen through the Up Next card: the same drawing, placed so it lines
/// up with the portrait above the card. `width` is the full width the portrait spans;
/// `inset` is how far the card sits in from its edge.
struct HeroBackdrop: View {
    let width: CGFloat
    let inset: CGFloat

    var body: some View {
        let imageWidth = width * 1.08
        // A GeometryReader takes the card's size whatever the drawing's, and pins it top-leading.
        GeometryReader { _ in
            Image(decorative: "GazzaHero")
                .resizable()
                .frame(width: imageWidth, height: imageWidth / 1.5)
                .offset(x: -width * 0.06 - inset, y: SketchHero.overlap - SketchHero.height(for: width))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Gazza's reactions, laid out as in the sketches: the speech balloon on top and the art
/// tucked under its tail. Scales down to fit `height`.
struct GazzaMoment: View {
    typealias Kind = SketchDialogue.Moment

    let kind: Kind
    let width: CGFloat
    var height: CGFloat = .infinity
    var inset: CGFloat = 23
    /// For the cleared moment: the celebration that's playing, or nil for the quiet pose.
    var celebrationID: UUID? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Drives the entrance: Gazza springs up and the balloon pops from its tail.
    @State private var appeared = false

    private var balloonWidth: CGFloat { min(width - 42, 360) }
    private var balloonHeight: CGFloat {
        balloonWidth * (kind == .cleared ? 0.786 : 0.644)
    }
    /// The quiet cleared pose has no balloon, so nothing is reserved for one.
    private var hasBalloon: Bool { kind != .cleared || celebrationID != nil }

    /// Height of the whole composition at full size.
    var naturalHeight: CGFloat {
        let artTop = hasBalloon ? balloonHeight - 10 : 0
        switch kind {
        case .cleared: return artTop + 3 + 246
        case .crowded: return artTop - 34 + 252
        }
    }

    var body: some View {
        let k = min(1, height / naturalHeight)
        let bw = balloonWidth * k, bh = balloonHeight * k
        let artTop = hasBalloon ? bh - 10 * k : 0
        let shown = appeared || reduceMotion
        ZStack(alignment: .top) {
            Group {
                switch kind {
                case .cleared:
                    FinitoClearedArt(celebrationID: celebrationID, width: (width - 2 * inset + 18) * k, height: 246 * k)
                        .offset(y: artTop + 3 * k)
                case .crowded:
                    Image(decorative: "GazzaOverwhelmed").resizable().scaledToFit()
                        .frame(width: (width - 4) * k, height: 252 * k)
                        .offset(y: artTop - 34 * k)
                }
            }
            .scaleEffect(shown ? 1 : 0.82, anchor: .bottom)
            .offset(y: shown ? 0 : 26)
            .opacity(shown ? 1 : 0)
            .animation(.spring(response: 0.42, dampingFraction: 0.58), value: shown)

            if hasBalloon {
                SketchDialogue(moment: kind, width: bw)
                    .frame(height: bh)
                    // Pops out of its tail, which points down at Gazza from the left.
                    .scaleEffect(shown ? 1 : 0.25, anchor: UnitPoint(x: 0.3, y: 1))
                    .opacity(shown ? 1 : 0)
                    .animation(.spring(response: 0.38, dampingFraction: 0.55).delay(0.1), value: shown)
            }
        }
        .frame(width: width, height: naturalHeight * k, alignment: .top)
        .allowsHitTesting(false)
        .onAppear { appeared = true }
    }
}

/// Today's tray in the header: a Limone badge counts today's finished tasks, finished
/// tiles fly into it, and it bounces when one lands.
struct TrayButton: View {
    let done: Int
    var landings = 0
    var size: CGFloat = 21
    /// Where the icon is on screen, for tiles flying in. Not state: writing it mustn't
    /// redraw the screen, which would move the icon and report again, round and round.
    let frame: FrameBox
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bounce = false

    var body: some View {
        Button(action: action) {
            SketchGlyph(kind: .sunset, size: size + 3)
                .background {
                    GeometryReader { g in
                        Color.clear
                            .onAppear { frame.frame = g.frame(in: .global) }
                            .onChange(of: g.frame(in: .global)) { _, f in frame.frame = f }
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if done > 0 {
                        Text("\(done)")
                            .font(Theme.text(10.5, .bold))
                            .foregroundStyle(Color(red: 0.165, green: 0.114, blue: 0.09))
                            .monospacedDigit()
                            .padding(.horizontal, 4)
                            .frame(minWidth: 16, minHeight: 16)
                            .background { Pigment(shape: Capsule(), color: Theme.butter) }
                            .overlay { PencilStroke(shape: Capsule(), width: 0.9) }
                            .offset(x: 9, y: -7)
                            .contentTransition(.numericText(value: Double(done)))
                    }
                }
                .scaleEffect(bounce ? 1.25 : 1)
                .frame(width: 38, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onChange(of: landings) { _, _ in
            guard !reduceMotion else { return }
            withAnimation(.spring(response: 0.18, dampingFraction: 0.5)) { bounce = true } completion: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.45)) { bounce = false }
            }
        }
        .accessibilityLabel("Today’s tray, \(done) done today")
        .accessibilityIdentifier("todayTray")
    }

    /// Where a flying tile ends: a small tile at the centre of the icon.
    static func target(in frame: CGRect) -> CGRect {
        CGRect(x: frame.midX - 6, y: frame.midY - 6, width: 12, height: 12)
    }
}

/// The big red + that floats over the bottom corner of the list.
struct FloatingPlusButton: View {
    var size: CGFloat = 58
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Pigment(shape: Circle(), color: Theme.tray)
                PencilStroke(shape: Circle(), opacity: 0.45, width: 1)
                SketchGlyph(kind: .plus, size: size * 0.48, color: Theme.ivory)
            }
            .frame(width: size, height: size)
            .shadow(color: Theme.ink.opacity(0.18), radius: 5, y: 3)
        }
        .buttonStyle(PopButtonStyle())
        .accessibilityLabel("Add a task")
        .accessibilityIdentifier("addTaskButton")
    }
}

/// Squeezes on press and springs back.
struct PopButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.5), value: configuration.isPressed)
    }
}

/// "Finished “…”  Undo", the brown slip that follows a finished task.
struct UndoToast: View {
    let title: String
    var onUndo: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text("Finished “\(title)”")
                .font(Theme.text(14, .medium))
                .foregroundStyle(Theme.ivory)
                .lineLimit(1)
            Spacer(minLength: 4)
            Button("Undo", action: onUndo)
                .buttonStyle(.plain)
                .font(Theme.text(14, .bold))
                .foregroundStyle(Theme.butter)
                .accessibilityIdentifier("undoButton")
        }
        .padding(.horizontal, 13)
        .frame(height: 47)
        .background { SketchShape(radius: 11).fill(Theme.trayInset) }
    }
}
