import SwiftUI

/// A hand-drawn toolbar glyph with a hover state.
struct GlyphButton: View {
    let kind: SketchGlyphKind
    var size: CGFloat = 20
    var active = false
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            SketchGlyph(kind: kind, size: size, color: active ? Theme.accent : Theme.ink)
                .frame(width: 34, height: 34)
                .background(hovering ? Theme.rule.opacity(0.45) : .clear, in: SketchShape(radius: 8))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
        // A glyph that stays lit (the pin) says so, not only in colour.
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}
