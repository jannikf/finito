import XCTest
@testable import Finito

/// What the share sheet turns into a task.
@MainActor
final class SharedTasksTests: XCTestCase {
    func testSharedTextIsTheTitle() {
        XCTAssertEqual(SharedTasks.title(text: "  Buy olive oil\n", url: nil), "Buy olive oil")
        XCTAssertEqual(SharedTasks.title(text: "Line one\n\nline two", url: nil), "Line one line two")
    }

    func testALinkWithAPageTitleNamesItsSite() {
        let url = URL(string: "https://www.example.com/recipes/pesto")!
        XCTAssertEqual(SharedTasks.title(text: "Basil pesto", url: url), "Basil pesto · example.com")
        XCTAssertEqual(SharedTasks.title(text: "Pesto on example.com", url: url), "Pesto on example.com")
    }

    func testABareLinkIsTheAddress() {
        let url = URL(string: "https://example.com/a")!
        XCTAssertEqual(SharedTasks.title(text: nil, url: url), "https://example.com/a")
        XCTAssertEqual(SharedTasks.title(text: "https://example.com/a", url: url), "https://example.com/a")
    }

    func testASharedTaskGoesAtTheEnd() {
        let store = FinitoStore(persistence: nil)
        store.add("Water the basil")
        store.add("Call Mom")
        let shared = TaskItem(title: "Read the pesto recipe", createdAt: Date(), sortKey: 0)
        store.appendShared(shared, syncs: false)
        XCTAssertEqual(store.tasks.map(\.title), ["Water the basil", "Call Mom", "Read the pesto recipe"])
        XCTAssertEqual(store.tasks.last?.id, shared.id)
        XCTAssertGreaterThan(store.tasks[2].sortKey, store.tasks[1].sortKey)
    }
}
