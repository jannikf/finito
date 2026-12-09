import SwiftUI

/// A page title in bold notebook type, an optional back chevron and a red trailing action,
/// over a pencil rule.
struct SketchNavHeader: View {
    /// A page's title: Completed, Settings, Trash and the rest.
    static let titleSize: CGFloat = 31
    /// How much lower than the header's own gap the iPhone's page titles sit, Today's among
    /// them, so every title lands on one line, the Duo shut or open.
    static let titleDrop: CGFloat = 12
    let title: String
    var subtitle: String? = nil
    var back: (() -> Void)? = nil
    /// What the back control says, and its name for VoiceOver: "Back", or where it leads.
    var backTitle: LocalizedStringKey = "Back"
    var trailing: (title: String, action: () -> Void)? = nil
    var inset: CGFloat = 23
    var inlineTitle = false
    var showsWordmark = true
    /// The iPhone's pages give it Today's size, so the wordmark doesn't jump between pages.
    var wordmarkSize = CGSize(width: 91, height: 38)
    /// Off where the page sets its title at the top of its own scrolling content instead.
    var showsTitle = true
    /// Room between the wordmark row and the title.
    var titleGap: CGFloat = 17

    var body: some View {
        VStack(alignment: .leading, spacing: titleGap) {
            HStack(spacing: 10) {
                if let back {
                    Button(action: back) {
                        HStack(spacing: 4) {
                            SketchGlyph(kind: .back, size: 18)
                            if !inlineTitle { Text(backTitle).font(Theme.text(14, .medium)) }
                        }
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(backTitle)
                }
                // Next to "‹ Back" the wordmark would read as part of the link.
                if showsWordmark && back == nil {
                    Image(decorative: "FinitoWordmark")
                        .resizable().scaledToFit()
                        .frame(width: wordmarkSize.width, height: wordmarkSize.height, alignment: .leading)
                        .accessibilityHidden(true)
                }
                if inlineTitle {
                    Rectangle().fill(Theme.rule).frame(width: 1, height: 36)
                    NotebookTitle(title: title, size: 26)
                }
                Spacer(minLength: 8)
                if let trailing {
                    Button(trailing.title, action: trailing.action)
                        .buttonStyle(.plain)
                        .font(Theme.text(15, .semibold))
                        .foregroundStyle(Theme.doneText)
                        .frame(minHeight: 44)
                }
            }
            // The same height with or without the wordmark: titles sit on one line page to page.
            .frame(minHeight: wordmarkSize.height)
            if !inlineTitle && showsTitle { VStack(alignment: .leading, spacing: 7) {
                NotebookTitle(title: title, size: Self.titleSize)
                if let subtitle {
                    Text(subtitle)
                        .font(Theme.text(14, .medium))
                        .foregroundStyle(Theme.faded)
                }
            } }
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, inset)
        .padding(.bottom, 6)
    }
}

/// A small bold section label above a card.
struct SketchSectionLabel: View {
    let title: String
    var body: some View {
        Text(title)
            .font(Theme.text(14, .bold))
            .foregroundStyle(Theme.faded)
            .padding(.leading, 2)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Archive rows

/// A finished task: a Limone tick, the title struck through in pencil, and the time.
struct ArchivedTaskRow: View {
    let title: String
    let time: Date
    var size: CGFloat = 17
    var showsRule = true
    var verticalPadding: CGFloat = 10
    /// Tapping the check puts the task back on today's list.
    var onReopen: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 16) {
                if let onReopen {
                    Button(action: onReopen) {
                        SketchCheck(size: 20, done: true)
                            // A bigger target than the circle, without making the row taller.
                            .padding(12)
                            .contentShape(Rectangle())
                            .padding(-12)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Reopen \(title)")
                    #if os(macOS)
                    .help("Put back on today’s list")
                    #endif
                } else {
                    SketchCheck(size: 20, done: true)
                }
                AdaptiveRow(spacing: 16) { stacked in
                    Text(title)
                        .font(Theme.text(size, .medium))
                        .foregroundStyle(Theme.ink)
                        .strikethrough(true, color: Theme.ink.opacity(0.65))
                        .fixedSize(horizontal: false, vertical: true)
                    if !stacked { Spacer(minLength: 8) }
                    Text(time, format: .dateTime.hour().minute())
                        .font(Theme.text(14))
                        .foregroundStyle(Theme.faded)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, verticalPadding)
            if showsRule { SketchRule(opacity: 0.55).padding(.leading, 36) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), done")
        .accessibilityValue(time.formatted(.dateTime.hour().minute()))
        .modifier(ReopenAction(onReopen: onReopen))
    }
}

/// A finished row that can be reopened does it on a double-tap, as the check does on a tap,
/// and names it in the actions; one that can't offers neither.
private struct ReopenAction: ViewModifier {
    let onReopen: (() -> Void)?

    func body(content: Content) -> some View {
        if let onReopen {
            content
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Puts it back on today’s list")
                .accessibilityAction { onReopen() }
                .accessibilityAction(named: "Reopen") { onReopen() }
        } else {
            content
        }
    }
}
