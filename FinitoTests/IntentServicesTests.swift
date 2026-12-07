import XCTest
@testable import Finito

/// What Siri and Shortcuts do to the list: add, ask what's up next, finish it.
@MainActor
final class IntentServicesTests: XCTestCase {
    private func makeServices(_ titles: [String] = []) -> IntentServices {
        let store = FinitoStore(persistence: nil)
        for title in titles { store.add(title) }
        return IntentServices(store: store, sync: nil)
    }

    func testAddPutsTheTaskAtTheEnd() async throws {
        let services = makeServices(["Water the basil"])
        let task = try await services.add("  Call Mom ")
        XCTAssertEqual(task.title, "Call Mom")
        XCTAssertEqual(services.store.tasks.map(\.title), ["Water the basil", "Call Mom"])
        XCTAssertFalse(services.entity(task).isUpNext)
    }

    func testAddToAnEmptyListIsUpNext() async throws {
        let services = makeServices()
        let task = try await services.add("Book a haircut")
        XCTAssertTrue(services.entity(task).isUpNext)
    }

    func testAddRefusesABlankTitle() async {
        let services = makeServices()
        do {
            _ = try await services.add("   ")
            XCTFail("A blank task was added")
        } catch {
            XCTAssertEqual(error as? FinitoIntentError, .emptyTitle)
        }
        XCTAssertTrue(services.store.tasks.isEmpty)
    }

    func testUpNextNamesTheFirstTaskAndCountsTheRest() {
        let services = makeServices(["Water the basil", "Call Mom", "Pay rent"])
        let upNext = services.upNext()
        XCTAssertEqual(upNext?.task.title, "Water the basil")
        XCTAssertEqual(upNext?.more, 2)
        XCTAssertNil(makeServices().upNext())
    }

    func testFinishUpNextFilesTheFirstTask() async {
        let services = makeServices(["Water the basil", "Call Mom"])
        let finished = await services.finishUpNext()
        XCTAssertEqual(finished?.task.title, "Water the basil")
        XCTAssertEqual(finished?.next?.title, "Call Mom")
        XCTAssertEqual(services.store.tasks.map(\.title), ["Call Mom"])
        XCTAssertEqual(services.store.filed.map(\.title), ["Water the basil"])
    }

    func testFinishUpNextOnAnEmptyListDoesNothing() async {
        let services = makeServices()
        let finished = await services.finishUpNext()
        XCTAssertNil(finished)
        XCTAssertTrue(services.store.filed.isEmpty)
    }

    func testCompleteFilesThatTaskOnly() async throws {
        let services = makeServices(["Water the basil", "Call Mom", "Pay rent"])
        let id = services.store.tasks[1].id
        let finished = try await services.complete(id)
        XCTAssertEqual(finished.task.title, "Call Mom")
        XCTAssertEqual(finished.next?.title, "Water the basil")
        XCTAssertEqual(services.store.tasks.map(\.title), ["Water the basil", "Pay rent"])
    }

    func testCompletingAGoneTaskSaysSo() async {
        let services = makeServices(["Water the basil"])
        do {
            _ = try await services.complete(UUID())
            XCTFail("A missing task was completed")
        } catch {
            XCTAssertEqual(error as? FinitoIntentError, .taskGone)
        }
        XCTAssertEqual(services.store.tasks.count, 1)
    }

    func testTodayTasksAreTheOpenOnesInOrder() {
        let services = makeServices(["Water the basil", "Call Mom"])
        XCTAssertEqual(services.todayTasks().map(\.title), ["Water the basil", "Call Mom"])
    }

    func testMakeUpNextMovesTheTaskToTheTop() async throws {
        let services = makeServices(["Water the basil", "Call Mom", "Pay rent"])
        let id = services.store.tasks[2].id
        let moved = try await services.makeUpNext(id)
        XCTAssertEqual(moved.title, "Pay rent")
        XCTAssertEqual(services.store.tasks.map(\.title), ["Pay rent", "Water the basil", "Call Mom"])
        XCTAssertTrue(services.entity(moved).isUpNext)
    }

    func testMakeUpNextOnAGoneTaskSaysSo() async {
        let services = makeServices(["Water the basil"])
        do {
            _ = try await services.makeUpNext(UUID())
            XCTFail("A missing task was moved")
        } catch {
            XCTAssertEqual(error as? FinitoIntentError, .taskGone)
        }
    }

    func testFocusFilterDefaultsMeanNoLimit() {
        var filter = FinitoFocusFilter()
        filter.showsReminders = true
        filter.lists = nil
        XCTAssertEqual(filter.limit, ReminderBridge.FocusLimit())
        filter.lists = []
        XCTAssertEqual(filter.limit, ReminderBridge.FocusLimit())
    }

    func testFocusFilterCanHideRemindersOrPickLists() {
        var filter = FinitoFocusFilter()
        filter.showsReminders = false
        filter.lists = [ReminderListEntity(id: "work", name: "Work")]
        XCTAssertEqual(filter.limit, ReminderBridge.FocusLimit(showsReminders: false, listIDs: nil))
        filter.showsReminders = true
        XCTAssertEqual(filter.limit, ReminderBridge.FocusLimit(showsReminders: true, listIDs: ["work"]))
    }

    func testTaskQueryEntitiesComeFromTheList() {
        let services = makeServices(["Water the basil", "Call Mom"])
        let entities = services.store.tasks.map { services.entity($0) }
        XCTAssertEqual(entities.map(\.title), ["Water the basil", "Call Mom"])
        XCTAssertEqual(entities.map(\.isUpNext), [true, false])
    }
}
