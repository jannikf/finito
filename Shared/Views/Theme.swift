import SwiftUI
import CoreText
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

enum Theme {
    static let paper = dynamic(light: 0xFFF8EC, dark: 0x251A17)
    static let slip = dynamic(light: 0xFFFAF1, dark: 0x3D2B26)
    /// The book's sage linen cover, showing past the pages where the Duo's controls stand.
    static let cover = dynamic(light: 0xC5CBB4, dark: 0x26291F)
    static let ink = dynamic(light: 0x2A1D17, dark: 0xFFF1DD)
    static let faded = dynamic(light: 0x705345, dark: 0xCFB5A5)
    /// Pencil rules between rows (the sketch's "fine" line).
    static let rule = dynamic(light: 0xD8C3AA, dark: 0x694C42)
    /// Shadows under paper: the ink in light mode, near-black in dark mode, where the ink is
    /// cream and a shadow of it would be a pale glow.
    static let shadow = dynamic(light: 0x2A1D17, dark: 0x0A0605)
    /// A lifted row while it's being reordered.
    static let highlight = dynamic(light: 0xFFF0C3, dark: 0x4A3A22)
    static let toggleOff = dynamic(light: 0xE7D5BF, dark: 0x5A4339)
    static let accent = dynamic(light: 0xD7362B, dark: 0xFF8A76)
    static let danger = accent
    /// The word Done, on its paper slip and in the Settings header: red on light paper, plain ink on dark, where red text reads harsh.
    static let doneText = dynamic(light: 0xD7362B, dark: 0xFFF1DD)
    static let pomodoro = pigment(0xD7362B)
    static let toast = pigment(0x742B25)
    static let butter = pigment(0xF6C945)
    static let ivory = pigment(0xFFF8EC)
    private static func pigment(_ hex: UInt32) -> Color {
        let (r, g, b) = rgb(hex)
        return Color(red: r, green: g, blue: b)
    }

    /// Avenir Next: the humanist sans of the Finito sketches.
    static func text(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .custom(avenirName(weight), size: size, relativeTo: .body)
    }
    static func avenirName(_ weight: Font.Weight) -> String {
        switch weight {
        case .heavy, .black: "AvenirNext-Heavy"
        case .bold: "AvenirNext-Bold"
        case .semibold: "AvenirNext-DemiBold"
        case .medium: "AvenirNext-Medium"
        default: "AvenirNext-Regular"
        }
    }
    /// The handwriting of the sketches: "A new day tomorrow." and the welcome headings.
    /// Gazza's handwriting: Caveat Medium, bundled (SIL Open Font License, Shared/Fonts).
    /// Sized relative to body text, so it follows Dynamic Type.
    static func hand(_ size: CGFloat) -> Font {
        _ = handwritingRegistered
        return .custom("Caveat", size: size, relativeTo: .body).weight(.medium)
    }

    private static let handwritingRegistered: Bool = {
        guard let url = Bundle.main.url(forResource: "Caveat", withExtension: "ttf") else { return false }
        return CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }()

    private static func rgb(_ hex: UInt32) -> (CGFloat, CGFloat, CGFloat) {
        (CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255)
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        #if os(watchOS)
        // The watch is always dark.
        let (r, g, b) = rgb(dark)
        return Color(red: r, green: g, blue: b)
        #elseif canImport(UIKit)
        Color(UIColor { traits in
            let (r, g, b) = rgb(traits.userInterfaceStyle == .dark ? dark : light)
            return UIColor(red: r, green: g, blue: b, alpha: 1)
        })
        #else
        Color(NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let (r, g, b) = rgb(isDark ? dark : light)
            return NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
        })
        #endif
    }
}

/// A horizontal line through the vertical middle of its rect. Trim it to "draw" a strike.
struct StrikeLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX - 2, y: rect.midY + 1))
        p.addLine(to: CGPoint(x: rect.maxX + 2, y: rect.midY - 1))
        return p
    }
}

/// Remembers where each row is on screen so a tile can fly from it. A reference
/// type on purpose: updating frames must not re-render the list.
@MainActor
final class FrameBook {
    var frames: [UUID: CGRect] = [:]
}

/// Remembers where one view is on screen, without re-rendering anything when it moves.
@MainActor
final class FrameBox {
    var frame: CGRect = .zero
}
