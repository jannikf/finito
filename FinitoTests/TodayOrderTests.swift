import XCTest
@testable import Finito

@MainActor
final class TodayOrderTests: XCTestCase {
    private func store(_ titles: [String]) -> FinitoStore {
        let s = FinitoStore(persistence: nil, now: { Date(timeIntervalSince1970: 100_000) })
        titles.forEach { s.add($0) }
        return s
    }

    func testDisplayedOrderPutsTheDraggedTaskAtItsSlot() {
        let s = store(["A", "B", "C"])
        var drag = RowDrag(id: s.tasks[2].id, from: 2, frames: [:], stackTop: 0)
        drag.to = 0
        XCTAssertEqual(TodayOrder.displayed(s.tasks, during: drag).map(\.title), ["C", "A", "B"])
        XCTAssertEqual(TodayOrder.displayed(s.tasks, during: nil).map(\.title), ["A", "B", "C"])
    }

    func testDraftSplit() {
        let s = store(["A", "B", "C"])
        XCTAssertEqual(TodayOrder.draftSplit(in: s.tasks, after: nil), 3)
        XCTAssertEqual(TodayOrder.draftSplit(in: s.tasks, after: s.tasks[0].id), 1)
        XCTAssertEqual(TodayOrder.draftSplit(in: s.tasks, after: UUID()), 3)
    }

    func testRenameReportsWhetherTheTitleChanged() {
        let s = store(["A"])
        let id = s.tasks[0].id
        XCTAssertFalse(s.renameReportingChange(id, to: "A"))
        XCTAssertFalse(s.renameReportingChange(id, to: "  "))
        XCTAssertTrue(s.renameReportingChange(id, to: "B"))
        XCTAssertEqual(s.tasks[0].title, "B")
    }

    func testMoveToTop() {
        let s = store(["A", "B", "C"])
        XCTAssertFalse(s.moveToTop(s.tasks[0].id))
        XCTAssertTrue(s.moveToTop(s.tasks[2].id))
        XCTAssertEqual(s.tasks.map(\.title), ["C", "A", "B"])
    }

    func testNeighbourOfARemovedTask() {
        let s = store(["A", "B", "C"])
        XCTAssertEqual(s.neighbour(ofRemoved: s.tasks[1].id), s.tasks[0].id)
        XCTAssertEqual(s.neighbour(ofRemoved: s.tasks[0].id), s.tasks[1].id)
        XCTAssertNil(store(["Only"]).neighbour(ofRemoved: UUID()))
        let one = store(["Only"])
        XCTAssertNil(one.neighbour(ofRemoved: one.tasks[0].id))
    }

    func testCommitDropMovesFromWhereTheTaskIsNow() {
        let s = store(["A", "B", "C"])
        var drag = RowDrag(id: s.tasks[0].id, from: 0, frames: [:], stackTop: 0)
        drag.to = 2
        XCTAssertTrue(s.commitDrop(drag))
        XCTAssertEqual(s.tasks.map(\.title), ["B", "C", "A"])
        XCTAssertFalse(s.commitDrop(drag))
    }
}
