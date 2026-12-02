import XCTest
@testable import Finito

@MainActor
final class FinitoStoreTests: XCTestCase {
    private let url = FileManager.default.temporaryDirectory.appendingPathComponent("finito-\(UUID()).json")
    private var clock = Date(timeIntervalSince1970: 1_780_000_000) // a fixed afternoon
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return c
    }()

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: url)
    }

    private func makeStore() -> FinitoStore {
        FinitoStore(persistence: FinitoPersistence(url: url), now: { [unowned self] in clock }, calendar: calendar)
    }

    func testAddAppendsToBottomAndIgnoresBlank() {
        let store = makeStore()
        store.add("Book a haircut")
        store.add("  Do laundry ")
        store.add("   ")
        store.add("Call Mom")
        XCTAssertEqual(store.tasks.map(\.title), ["Book a haircut", "Do laundry", "Call Mom"])
    }

    func testOrderPersistsAcrossLaunches() {
        let store = makeStore()
        ["A", "B", "C"].forEach { store.add($0) }
        store.move(fromOffsets: IndexSet(integer: 2), toOffset: 0)
        XCTAssertEqual(makeStore().tasks.map(\.title), ["C", "A", "B"])
    }

    func testRenameAndDelete() {
        let store = makeStore()
        let a = store.add("Cal Mom")!
        let b = store.add("Junk")!
        store.rename(a.id, to: "Call Mom")
        store.rename(a.id, to: "   ") // blank is ignored
        store.delete(b.id)
        XCTAssertEqual(store.tasks.map(\.title), ["Call Mom"])
    }

    func testFilingScoresAPointAndUndoRestoresPosition() {
        let store = makeStore()
        ["Call Mom", "Book a haircut", "Do laundry"].forEach { store.add($0) }
        let middle = store.tasks[1]
        let receipt = store.file(middle.id)!
        XCTAssertEqual(store.tasks.map(\.title), ["Call Mom", "Do laundry"])
        XCTAssertEqual(store.filedToday.count, 1)

        store.undo(receipt)
        XCTAssertEqual(store.tasks.map(\.title), ["Call Mom", "Book a haircut", "Do laundry"])
        XCTAssertEqual(store.filedToday.count, 0)
        XCTAssertEqual(store.tasks[1].id, middle.id)
    }

    func testNewDayResetsCountButKeepsOpenTasksInOrder() {
        let store = makeStore()
        ["Call Mom", "Book a haircut", "Do laundry"].forEach { store.add($0) }
        store.file(store.tasks[0].id)
        XCTAssertEqual(store.filedToday.count, 1)

        clock = calendar.date(byAdding: .day, value: 1, to: clock)!
        let tomorrow = makeStore()
        XCTAssertEqual(tomorrow.filedToday.count, 0)
        XCTAssertEqual(tomorrow.tasks.map(\.title), ["Book a haircut", "Do laundry"])

        // Same instance rolling over (app left open past midnight).
        store.refreshDay()
        XCTAssertEqual(store.filedToday.count, 0)
    }

    func testArchiveGroupsByDayNewestFirst() {
        let store = makeStore()
        ["1", "2", "3"].forEach { store.add($0) }
        store.file(store.tasks[0].id)
        clock = calendar.date(byAdding: .day, value: 1, to: clock)!
        store.file(store.tasks[0].id)
        store.file(store.tasks[0].id)

        let days = store.archiveDays
        XCTAssertEqual(days.count, 2)
        XCTAssertEqual(days[0].items.map(\.title), ["2", "3"])
        XCTAssertEqual(days[1].items.map(\.title), ["1"])
    }

    func testClickIsValidWAV() {
        let wav = FinitoFeedback.makeClickWAV()
        XCTAssertEqual(String(decoding: wav.prefix(4), as: UTF8.self), "RIFF")
        XCTAssertEqual(String(decoding: wav[8..<12], as: UTF8.self), "WAVE")
        XCTAssertTrue((4_000..<10_000).contains(wav.count))
    }
}
