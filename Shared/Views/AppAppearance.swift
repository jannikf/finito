import SwiftUI
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// The appearance chosen in Settings: follow the system, or always light or dark.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    static var current: AppAppearance {
        UserDefaults.standard.string(forKey: SettingsKey.appearance).flatMap(AppAppearance.init) ?? .system
    }

    /// Applies the appearance to every window, sheets and panels included.
    @MainActor
    func apply() {
        #if canImport(UIKit)
        let style: UIUserInterfaceStyle = switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.overrideUserInterfaceStyle = style }
        }
        #else
        NSApp.appearance = switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
        #endif
    }
}
