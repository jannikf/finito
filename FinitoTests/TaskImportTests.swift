import XCTest
@testable import Finito

/// Settings → Import tasks: a Todoist backup, any CSV, or a plain list (#13, #14).
@MainActor
final class TaskImportTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return c
    }()
    private var today: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 12))! }

    override func tearDown() {
        for feature in Feature.allCases { UserDefaults.standard.removeObject(forKey: feature.key) }
        super.tearDown()
    }

    private func read(_ text: String, _ name: String = "tasks.txt", understands: Bool = true) -> TaskImport.Result {
        TaskImport.read(Data(text.utf8), fileName: name, understands: understands, today: today, calendar: calendar)
    }

    private func day(_ d: Int, month: Int = 12, year: Int = 2026) -> TaskPlan {
        .on(calendar.date(from: DateComponents(year: year, month: month, day: d))!, calendar: calendar)
    }

    func testTodoistBackup() {
        let csv = """
        TYPE,CONTENT,DESCRIPTION,PRIORITY,INDENT,AUTHOR,RESPONSIBLE,DATE,DATE_LANG,TIMEZONE,DURATION,DURATION_UNIT
        section,Home,,,,,,,,,,
        task,Buy **milk** @errands,,4,1,Me,,tomorrow,en,Europe/Copenhagen,,
        note,Semi-skimmed,,,,,,,,,,
        task,Pay rent,,4,1,Me,,every 1st,en,Europe/Copenhagen,,
        task,[Read the doc](https://example.com),,4,1,Me,,,en,,45,minute
        task,"Plan trip, with Anna",,4,1,Me,,Dec 24,en,,,
        """
        let result = read(csv, "Home.csv")
        XCTAssertEqual(result.source, .todoist)
        XCTAssertEqual(result.items.map(\.title), ["Buy milk", "Pay rent", "Read the doc", "Plan trip, with Anna"])
        XCTAssertEqual(result.items[0].plan, day(8))
        XCTAssertNotNil(result.items[1].rule)
        XCTAssertEqual(result.items[2].estimate, 45)
        XCTAssertNil(result.items[2].plan)
        XCTAssertEqual(result.items[3].plan, day(24))
    }

    func testSpreadsheetWithHeader() {
        let csv = """
        Title;Due date;Completed
        Call the bank;2026-12-10;
        Old thing;2026-12-01;yes
        "Fix ""the"" gate";24.12.2026;no
        Water plants;2026-11-30;
        """
        let result = read(csv, "export.csv")
        XCTAssertEqual(result.source, .csv)
        XCTAssertEqual(result.items.map(\.title), ["Call the bank", "Fix \"the\" gate", "Water plants"])
        XCTAssertEqual(result.items[0].plan, day(10))
        XCTAssertEqual(result.items[1].plan, day(24))
        XCTAssertNil(result.items[2].plan, "A day already past comes to today")
    }

    func testSpreadsheetWithoutAHeaderTakesTheFirstColumn() {
        let result = read("Buy bread,2\nCall mum,1\n", "list.csv")
        XCTAssertEqual(result.items.map(\.title), ["Buy bread", "Call mum"])
    }

    func testQuotedFieldsCanHoldLineBreaks() {
        let rows = TaskImport.parseCSV("a,b\n\"one\ntwo\",x\n")
        XCTAssertEqual(rows, [["a", "b"], ["one\ntwo", "x"]])
    }

    func testMarkdownChecklistAndTaskPaper() {
        let text = """
        # Groceries
        - [ ] Buy eggs
        - [x] Buy flour
        * Call mum tomorrow
        1. Write report 2h
        Home:
        \t- Fix the tap @due(2026-12-20) @home
        \t- Old one @done(2026-12-01)
        ☐ Book dentist
        ✓ Sent the letter
        """
        let result = read(text, "Things.taskpaper")
        XCTAssertEqual(result.source, .list)
        XCTAssertEqual(result.items.map(\.title), ["Buy eggs", "Call mum", "Write report", "Fix the tap", "Book dentist"])
        XCTAssertEqual(result.items[1].plan, day(8))
        XCTAssertEqual(result.items[2].estimate, 120)
        XCTAssertEqual(result.items[3].plan, day(20))
    }

    func testWordsStayWhenUnderstandingIsOff() {
        let result = read("Call mum tomorrow\n", understands: false)
        XCTAssertEqual(result.items, [TaskImport.Item(title: "Call mum tomorrow")])
    }

    func testByteOrderMarkAndWindowsLineEnds() {
        let result = read("\u{FEFF}Buy milk\r\nBuy bread\r\n")
        XCTAssertEqual(result.items.map(\.title), ["Buy milk", "Buy bread"])
    }

    func testImportGoesToTheEndOfTodayInOrder() {
        let s = FinitoStore(persistence: nil, now: { self.today }, calendar: calendar)
        s.add("Already here")
        let items = read("Buy eggs\nCall mum tomorrow\nLearn Italian").items
        XCTAssertEqual(s.importTasks(items), 3)
        XCTAssertEqual(s.tasks.map(\.title), ["Already here", "Buy eggs", "Learn Italian"])
        XCTAssertEqual(s.later.map(\.title), ["Call mum"])
    }

    func testUndatedCanGoToSomeday() {
        let s = FinitoStore(persistence: nil, now: { self.today }, calendar: calendar)
        s.importTasks(read("Learn Italian\nBuy eggs").items, undated: .someday)
        XCTAssertTrue(s.tasks.isEmpty)
        XCTAssertEqual(s.later.map(\.plan), [.someday, .someday])
    }

    func testPlansRespectAdvanced() {
        UserDefaults.standard.set(false, forKey: Feature.laterDays.key)
        let s = FinitoStore(persistence: nil, now: { self.today }, calendar: calendar)
        s.importTasks(read("Call mum tomorrow").items)
        XCTAssertEqual(s.tasks.map(\.title), ["Call mum"])
    }
}
