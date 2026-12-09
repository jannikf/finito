import XCTest
@testable import Finito

/// The quick-capture shortcut as Settings stores it.
@MainActor
final class QuickCaptureShortcutTests: XCTestCase {
    private let key = SettingsKey.quickCaptureShortcut

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: key)
        super.tearDown()
    }

    func testUnsetMeansControlOptionSpace() {
        UserDefaults.standard.removeObject(forKey: key)
        XCTAssertEqual(QuickCaptureShortcut.current, .controlOptionSpace)
    }

    func testTheStoredChoiceIsUsed() {
        UserDefaults.standard.set(QuickCaptureShortcut.off.rawValue, forKey: key)
        XCTAssertEqual(QuickCaptureShortcut.current, .off)
        UserDefaults.standard.set(QuickCaptureShortcut.controlOptionN.rawValue, forKey: key)
        XCTAssertEqual(QuickCaptureShortcut.current, .controlOptionN)
    }

    func testAnUnknownValueFallsBack() {
        UserDefaults.standard.set("hyperKey", forKey: key)
        XCTAssertEqual(QuickCaptureShortcut.current, .controlOptionSpace)
    }
}
