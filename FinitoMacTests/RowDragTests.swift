import XCTest
@testable import Finito

/// The panel's drop slots: an Up Next card 102 tall, then rows 45 tall.
final class RowDragTests: XCTestCase {
    let ids = (0..<4).map { _ in UUID() }
    var frames: [UUID: CGRect] {
        [ids[0]: CGRect(x: 0, y: 0, width: 360, height: 102),
         ids[1]: CGRect(x: 0, y: 111, width: 360, height: 45),
         ids[2]: CGRect(x: 0, y: 156, width: 360, height: 45),
         ids[3]: CGRect(x: 0, y: 201, width: 360, height: 45)]
    }

    private func drag(_ index: Int) -> RowDrag {
        RowDrag(id: ids[index], from: index, frames: frames, stackTop: 0)
    }

    func testTakesTheTopSpotOnceOverTheCardsLowerPart() {
        var d = drag(2)  // middle at 178.5
        // Over the card's bottom edge, not yet past its line: stays second.
        XCTAssertTrue(d.track(-80, order: ids))  // 98.5: past row 1's middle, so slot 1
        XCTAssertEqual(d.to, 1)
        // The card's line is at 90, the dead zone 10: in at 80 or above.
        XCTAssertFalse(d.track(-95, order: ids))  // 83.5
        XCTAssertEqual(d.to, 1)
        XCTAssertTrue(d.track(-100, order: ids))  // 78.5
        XCTAssertEqual(d.to, 0)
    }

    func testHoldsItsSlotInsideTheDeadZone() {
        var d = drag(2)
        _ = d.track(-100, order: ids)
        XCTAssertEqual(d.to, 0)
        // Back down to just past the line: no flip back.
        XCTAssertFalse(d.track(-85, order: ids))  // 93.5
        XCTAssertEqual(d.to, 0)
        XCTAssertTrue(d.track(-75, order: ids))   // 103.5
        XCTAssertEqual(d.to, 1)
    }

    func testUpNextKeepsItsPlaceWhileTheListScrollsUpToIt() {
        var d = drag(2)
        XCTAssertTrue(d.track(-150, order: ids, keepsUpNext: true))  // 28.5: over the card
        XCTAssertEqual(d.to, 1)
        // At the top of the list: now it can land there.
        XCTAssertTrue(d.track(-150, order: ids))
        XCTAssertEqual(d.to, 0)
    }

    func testDraggingTheUpNextCardDown() {
        var d = drag(0)  // middle at 51
        XCTAssertFalse(d.track(70, order: ids))  // 121: row 1's middle is 133.5
        XCTAssertEqual(d.to, 0)
        XCTAssertTrue(d.track(95, order: ids))   // 146
        XCTAssertEqual(d.to, 1)
        XCTAssertTrue(d.track(500, order: ids))
        XCTAssertEqual(d.to, 3)
    }

    func testMoveArguments() {
        XCTAssertNil(RowDrag.move(from: 2, to: 2, count: 4))
        XCTAssertEqual(RowDrag.move(from: 2, to: 0, count: 4)?.destination, 0)
        XCTAssertEqual(RowDrag.move(from: 0, to: 3, count: 4)?.destination, 4)
        // A slot past the end, after a sync shortened the list, lands last.
        XCTAssertEqual(RowDrag.move(from: 0, to: 7, count: 3)?.destination, 3)
    }

    func testSlipStaysUnderThePointerWhenTheListShifts() {
        var d = drag(1)
        _ = d.track(-20, order: ids)
        // The list moved up 30 under a still pointer: the slip is drawn 30 lower in it.
        XCTAssertEqual(d.centre(stackTop: -30), 133.5 - 20 + 30)
    }
}
