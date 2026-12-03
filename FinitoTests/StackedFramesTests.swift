#if os(iOS)
import XCTest
@testable import Finito

/// The drop slots for a carried task come from the rows' heights, lined up on the lifted row,
/// so rows scrolled out of sight (with no live frame) still get the right place. iPhone only:
/// the Mac test target builds this folder too.
@MainActor
final class StackedFramesTests: XCTestCase {
    func testRowsOutOfSightAreLaidOutFromTheLiftedRow() {
        let tasks = (0..<5).map { TaskItem(title: "Task \($0)", createdAt: .now, sortKey: Double($0)) }
        // Only the last two rows are on screen; one wraps onto two lines.
        let measured: [UUID: CGRect] = [
            tasks[3].id: CGRect(x: 23, y: 400, width: 300, height: 66),
            tasks[4].id: CGRect(x: 23, y: 466, width: 300, height: 45),
        ]
        let frames = TodayView.stackedFrames(of: tasks, measured: measured, lining: 4, upWith: measured[tasks[4].id]!)

        XCTAssertEqual(frames[tasks[4].id], measured[tasks[4].id])
        XCTAssertEqual(frames[tasks[3].id], measured[tasks[3].id])
        // Unseen rows default to one line; Up Next is a card with 14pt under it.
        XCTAssertEqual(frames[tasks[2].id]?.minY, 355)
        XCTAssertEqual(frames[tasks[1].id]?.minY, 310)
        XCTAssertEqual(frames[tasks[0].id]?.minY, 310 - 14 - 102)
        XCTAssertEqual(frames[tasks[0].id]?.height, 102)
    }
}
#endif
