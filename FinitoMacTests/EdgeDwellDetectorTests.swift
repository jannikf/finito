import XCTest
@testable import Finito

final class EdgeDwellDetectorTests: XCTestCase {
    let main = CGRect(x: 0, y: 0, width: 1920, height: 1080)

    func testTriggersOnlyAfterResting() {
        var d = EdgeDwellDetector(delay: 0.35)
        let edge = CGPoint(x: 1919.5, y: 500)
        XCTAssertNil(d.update(cursor: CGPoint(x: 900, y: 500), screens: [main], buttonsDown: false, now: -1))
        XCTAssertNil(d.update(cursor: edge, screens: [main], buttonsDown: false, now: 0))
        XCTAssertNil(d.update(cursor: edge, screens: [main], buttonsDown: false, now: 0.3))
        XCTAssertEqual(d.update(cursor: edge, screens: [main], buttonsDown: false, now: 0.36), 0)
        // Fires once; must leave the edge before firing again.
        XCTAssertNil(d.update(cursor: edge, screens: [main], buttonsDown: false, now: 2))
        XCTAssertNil(d.update(cursor: CGPoint(x: 900, y: 500), screens: [main], buttonsDown: false, now: 2.1))
        XCTAssertNil(d.update(cursor: edge, screens: [main], buttonsDown: false, now: 2.2))
        XCTAssertEqual(d.update(cursor: edge, screens: [main], buttonsDown: false, now: 2.6), 0)
    }

    func testCursorParkedOnEdgeAtLaunchDoesNotTrigger() {
        var d = EdgeDwellDetector(delay: 0.1)
        let edge = CGPoint(x: 1919.5, y: 500)
        XCTAssertNil(d.update(cursor: edge, screens: [main], buttonsDown: false, now: 0))
        XCTAssertNil(d.update(cursor: edge, screens: [main], buttonsDown: false, now: 5))
    }

    func testPassingThroughDoesNotTrigger() {
        var d = EdgeDwellDetector(delay: 0.35)
        XCTAssertNil(d.update(cursor: CGPoint(x: 1919.5, y: 500), screens: [main], buttonsDown: false, now: 0))
        XCTAssertNil(d.update(cursor: CGPoint(x: 1800, y: 500), screens: [main], buttonsDown: false, now: 0.2))
        XCTAssertNil(d.update(cursor: CGPoint(x: 1919.5, y: 500), screens: [main], buttonsDown: false, now: 0.4))
    }

    func testIgnoresDragsCornersAndSeams() {
        var d = EdgeDwellDetector(delay: 0.1)
        let edge = CGPoint(x: 1919.5, y: 500)
        _ = d.update(cursor: CGPoint(x: 900, y: 500), screens: [main], buttonsDown: false, now: -1)
        XCTAssertNil(d.update(cursor: edge, screens: [main], buttonsDown: true, now: 0))
        XCTAssertNil(d.update(cursor: edge, screens: [main], buttonsDown: true, now: 1))
        // Hot-corner area.
        XCTAssertNil(d.update(cursor: CGPoint(x: 1919.5, y: 2), screens: [main], buttonsDown: false, now: 2))
        XCTAssertNil(d.update(cursor: CGPoint(x: 1919.5, y: 2), screens: [main], buttonsDown: false, now: 3))
        // A second display to the right: the seam is not an edge, the far edge is.
        let right = CGRect(x: 1920, y: 0, width: 1440, height: 900)
        var d2 = EdgeDwellDetector(delay: 0.1)
        _ = d2.update(cursor: CGPoint(x: 900, y: 500), screens: [main, right], buttonsDown: false, now: -1)
        XCTAssertNil(d2.update(cursor: edge, screens: [main, right], buttonsDown: false, now: 0))
        XCTAssertNil(d2.update(cursor: edge, screens: [main, right], buttonsDown: false, now: 1))
        let far = CGPoint(x: 3359.5, y: 400)
        XCTAssertNil(d2.update(cursor: far, screens: [main, right], buttonsDown: false, now: 2))
        XCTAssertEqual(d2.update(cursor: far, screens: [main, right], buttonsDown: false, now: 2.2), 1)
    }

    func testLeftSideUsesTheLeftEdge() {
        var d = EdgeDwellDetector(delay: 0.1)
        d.side = .left
        _ = d.update(cursor: CGPoint(x: 900, y: 500), screens: [main], buttonsDown: false, now: -1)
        XCTAssertNil(d.update(cursor: CGPoint(x: 1919.5, y: 500), screens: [main], buttonsDown: false, now: 0))
        XCTAssertNil(d.update(cursor: CGPoint(x: 1919.5, y: 500), screens: [main], buttonsDown: false, now: 1),
                     "the right edge does nothing")
        XCTAssertNil(d.update(cursor: CGPoint(x: 0.5, y: 500), screens: [main], buttonsDown: false, now: 2))
        XCTAssertEqual(d.update(cursor: CGPoint(x: 0.5, y: 500), screens: [main], buttonsDown: false, now: 2.2), 0)
    }

    func testLeftSideIgnoresTheSeamWithADisplayToTheLeft() {
        var d = EdgeDwellDetector(delay: 0.1)
        d.side = .left
        let leftScreen = CGRect(x: -1440, y: 0, width: 1440, height: 900)
        _ = d.update(cursor: CGPoint(x: 900, y: 500), screens: [main, leftScreen], buttonsDown: false, now: -1)
        XCTAssertNil(d.update(cursor: CGPoint(x: 0.5, y: 500), screens: [main, leftScreen], buttonsDown: false, now: 0))
        XCTAssertNil(d.update(cursor: CGPoint(x: 0.5, y: 500), screens: [main, leftScreen], buttonsDown: false, now: 1),
                     "a seam between displays is not an edge")
        XCTAssertNil(d.update(cursor: CGPoint(x: -1439.5, y: 500), screens: [main, leftScreen], buttonsDown: false, now: 2))
        XCTAssertEqual(d.update(cursor: CGPoint(x: -1439.5, y: 500), screens: [main, leftScreen], buttonsDown: false, now: 2.2), 1)
    }
}
