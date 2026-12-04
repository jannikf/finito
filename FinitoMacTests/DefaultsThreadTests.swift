import XCTest

/// The system writes some defaults from a background queue on a Mac's first launch (as on a
/// fresh CI runner). The panel listens for defaults changes on the main actor; this crashed the
/// test host before any test ran, until it heard them on the main queue.
final class DefaultsThreadTests: XCTestCase {
    func testDefaultsChangedOffTheMainThreadDoesNotCrash() {
        let written = expectation(description: "written")
        DispatchQueue.global().async {
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "defaultsThreadProbe")
            written.fulfill()
        }
        wait(for: [written], timeout: 5)
        UserDefaults.standard.removeObject(forKey: "defaultsThreadProbe")
    }
}
