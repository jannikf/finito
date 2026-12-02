import Foundation
#if os(macOS)
import Security
#endif

/// Which iCloud database this build talks to. Builds run from Xcode use the Development
/// environment; TestFlight, App Store and Developer ID builds use Production. The two
/// databases are separate, so each keeps its own sync bookkeeping. On the first launch
/// against an environment, the local tasks are uploaded to it.
enum CloudEnvironment: String, Sendable {
    case development, production

    static let current = detect()

    var stateFileName: String {
        switch self {
        case .development: "sync-state.json"
        case .production: "sync-state-production.json"
        }
    }

    private static func detect() -> CloudEnvironment {
        #if targetEnvironment(simulator)
        return .development
        #elseif os(macOS)
        // Developer ID builds say so explicitly; otherwise the push environment tells.
        if let value = entitlement("com.apple.developer.icloud-container-environment") as? String {
            return value.lowercased() == "production" ? .production : .development
        }
        if let value = entitlement("com.apple.developer.aps-environment") as? String {
            return value == "production" ? .production : .development
        }
        return .production
        #else
        // Only builds installed from Xcode carry a provisioning profile.
        return Bundle.main.path(forResource: "embedded", ofType: "mobileprovision") == nil ? .production : .development
        #endif
    }

    #if os(macOS)
    private static func entitlement(_ key: String) -> Any? {
        guard let task = SecTaskCreateFromSelf(nil) else { return nil }
        return SecTaskCopyValueForEntitlement(task, key as CFString, nil)
    }
    #endif
}
