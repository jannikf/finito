#if os(iOS)
import XCTest
@testable import Finito

/// The Action button's quick add is taken once, however long Today takes to appear.
@MainActor
final class QuickAddRequestTests: XCTestCase {
    func testARequestIsTakenOnce() {
        let request = QuickAddRequest.shared
        _ = request.take()
        let before = request.number
        request.ask()
        XCTAssertEqual(request.number, before + 1)
        XCTAssertTrue(request.take())
        XCTAssertFalse(request.take())
    }
}
#endif
