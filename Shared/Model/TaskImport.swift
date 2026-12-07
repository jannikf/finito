import Foundation
import UniformTypeIdentifiers

/// A one-off import for people moving in from another app (#13, #14): a Todoist backup, any
/// CSV with a column of titles, or a plain list: text, a Markdown checklist, TaskPaper, or
/// to-dos copied out of Things (one per line). Finished items stay behind; dates, repeats
/// and lengths come along where the file says them.
enum TaskImport {
    struct Item: Equatable, Sendable {
        var title: String
        var plan: TaskPlan?
        var rule: RepeatRule?
        var estimate: Int?
    }

    enum Source: Equatable, Sendable {
        case todoist, csv, list

        var name: String {
            switch self {
            case .todoist: String(localized: "a Todoist backup")
            case .csv: String(localized: "a spreadsheet")
            case .list: String(localized: "a list")
            }
        }
    }

    struct Result: Equatable, Sendable {
        var source: Source
        var items: [Item]
    }

    /// What the file picker offers: spreadsheets saved as CSV, plain text and Markdown, and
    /// TaskPaper (what Things and others export).
    static var fileTypes: [UTType] {
        [.commaSeparatedText, .tabSeparatedText, .plainText, .text]
            + ["taskpaper", "md", "markdown"].compactMap { UTType(filenameExtension: $0) }
    }

    /// The most one import brings in.
    static let limit = 500

    /// Reads a file's contents. `understands` reads "tomorrow", "every Monday", "30m" in the
    /// titles, as typing a task does.
    static func read(_ data: Data, fileName: String, understands: Bool = true,
                     today: Date, calendar: Calendar) -> Result {
        let text = decode(data)
        let ext = (fileName as NSString).pathExtension.lowercased()
        let rows = ext == "csv" || ext == "tsv" || looksLikeCSV(text) ? parseCSV(text) : nil
        let result: Result
        if let rows, let header = rows.first, isTodoist(header) {
            result = Result(source: .todoist, items: todoist(rows, today: today, calendar: calendar))
        } else if let rows {
            result = Result(source: .csv, items: csv(rows, understands: understands, today: today, calendar: calendar))
        } else {
            result = Result(source: .list, items: list(text, understands: understands, today: today, calendar: calendar))
        }
        return Result(source: result.source, items: Array(result.items.prefix(limit)))
    }

    // MARK: Text

    private static func decode(_ data: Data) -> String {
        var text = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .utf16)
            ?? String(data: data, encoding: .isoLatin1) ?? ""
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        return text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    }

    /// A header line with the delimiter in it, and the next line as many fields.
    private static func looksLikeCSV(_ text: String) -> Bool {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true).prefix(2)
        guard lines.count == 2 else { return false }
        let d = delimiter(of: String(lines[0]))
        let first = lines[0].filter { $0 == d }.count
        return first >= 1 && lines[1].filter({ $0 == d }).count >= first
            && !lines[0].trimmingCharacters(in: .whitespaces).hasPrefix("-")
    }

    private static func delimiter(of line: String) -> Character {
        [",", ";", "\t"].max { a, b in line.filter { $0 == a }.count < line.filter { $0 == b }.count } ?? ","
    }

    /// RFC 4180, more or less: quoted fields with doubled quotes and line breaks inside;
    /// comma, semicolon (as spreadsheets in Danish and Italian save) or tab between fields.
    static func parseCSV(_ text: String) -> [[String]] {
        let firstLine = text.prefix { $0 != "\n" }
        let d = delimiter(of: String(firstLine))
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var quoted = false
        var chars = text.makeIterator()
        var pending: Character? = nil
        func next() -> Character? {
            if let p = pending { pending = nil; return p }
            return chars.next()
        }
        while let c = next() {
            if quoted {
                if c == "\"" {
                    if let n = next() {
                        if n == "\"" { field.append("\"") } else { quoted = false; pending = n }
                    } else { quoted = false }
                } else { field.append(c) }
            } else if c == "\"" && field.isEmpty {
                quoted = true
            } else if c == d {
                row.append(field); field = ""
            } else if c == "\n" {
                row.append(field); field = ""
                if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
                row = []
            } else {
                field.append(c)
            }
        }
        row.append(field)
        if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
        return rows
    }

    // MARK: Todoist

    private static func isTodoist(_ header: [String]) -> Bool {
        let h = header.map { $0.trimmingCharacters(in: .whitespaces).uppercased() }
        return h.contains("TYPE") && h.contains("CONTENT")
    }

    /// Todoist's backup: a row per task, section and note. Its dates are said in words
    /// ("every mon", "tomorrow", "Dec 24"); its durations are minutes or days.
    private static func todoist(_ rows: [[String]], today: Date, calendar: Calendar) -> [Item] {
        let header = rows[0].map { $0.trimmingCharacters(in: .whitespaces).uppercased() }
        func column(_ name: String) -> Int? { header.firstIndex(of: name) }
        guard let type = column("TYPE"), let content = column("CONTENT") else { return [] }
        let date = column("DATE"), duration = column("DURATION"), unit = column("DURATION_UNIT")
        return rows.dropFirst().compactMap { row in
            func field(_ i: Int?) -> String {
                guard let i, i < row.count else { return "" }
                return row[i].trimmingCharacters(in: .whitespaces)
            }
            guard field(type).lowercased() == "task" else { return nil }
            let title = plain(todoistTitle(field(content)))
            guard !title.isEmpty else { return nil }
            var item = Item(title: title)
            when(field(date), into: &item, today: today, calendar: calendar)
            if let amount = Int(field(duration)), amount > 0 {
                let minutes = field(unit).lowercased().hasPrefix("day") ? amount * 8 * 60 : amount
                if (1...(12 * 60)).contains(minutes) { item.estimate = minutes }
            }
            return item
        }
    }

    /// Todoist marks up titles: "[Label](https://…)" links and "**bold**".
    private static func todoistTitle(_ s: String) -> String {
        var t = s.replacingOccurrences(of: #"\[([^\]]*)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
        t = t.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "")
        // Labels typed into the title ("@errands") stay in Todoist.
        t = t.replacingOccurrences(of: #"(^|\s)@[\p{L}\p{N}_-]+"#, with: "", options: .regularExpression)
        return t
    }

    // MARK: Spreadsheets

    private static let titleNames = ["title", "task", "tasks", "name", "content", "subject", "todo", "to-do", "to do",
                                     "item", "description", "titel", "opgave", "navn", "titolo", "attività", "nome"]
    private static let dateNames = ["due", "due date", "duedate", "date", "deadline", "when", "start date",
                                    "dato", "forfaldsdato", "frist", "deadline", "scadenza", "data"]
    private static let doneNames = ["completed", "done", "complete", "is completed", "status", "finished",
                                    "udført", "færdig", "fatto", "completato", "completata"]

    private static func csv(_ rows: [[String]], understands: Bool, today: Date, calendar: Calendar) -> [Item] {
        let header = rows[0].map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        let titleColumn = titleNames.lazy.compactMap { header.firstIndex(of: $0) }.first
        let hasHeader = titleColumn != nil
        let title = titleColumn ?? 0
        let date = hasHeader ? dateNames.lazy.compactMap { header.firstIndex(of: $0) }.first : nil
        let done = hasHeader ? doneNames.lazy.compactMap { header.firstIndex(of: $0) }.first : nil
        return rows.dropFirst(hasHeader ? 1 : 0).compactMap { row in
            func field(_ i: Int?) -> String {
                guard let i, i < row.count else { return "" }
                return row[i].trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if isDone(field(done)) { return nil }
            let raw = plain(field(title))
            guard !raw.isEmpty else { return nil }
            var item = understood(raw, understands: understands, today: today, calendar: calendar)
            if item.plan == nil, item.rule == nil { when(field(date), into: &item, today: today, calendar: calendar) }
            return item
        }
    }

    private static func isDone(_ s: String) -> Bool {
        ["true", "yes", "y", "1", "x", "done", "completed", "complete", "finished", "ja", "sì", "si", "fatto",
         "udført", "færdig"].contains(s.lowercased())
    }

    // MARK: Lists

    /// One task a line. Bullets, checkboxes and numbers go; ticked items, headings and
    /// TaskPaper projects ("Home:") stay behind. TaskPaper's @due(…) is read, its other tags
    /// dropped.
    private static func list(_ text: String, understands: Bool, today: Date, calendar: Calendar) -> [Item] {
        text.split(separator: "\n").compactMap { line in
            var s = line.trimmingCharacters(in: .whitespaces)
            guard !s.isEmpty, !s.hasPrefix("#") else { return nil }
            if s.range(of: #"^([-*+•]\s*)?\[[xX✓✔]\]"#, options: .regularExpression) != nil
                || s.hasPrefix("✓") || s.hasPrefix("✔") || s.hasPrefix("☑")
                || s.range(of: #"@done\b"#, options: .regularExpression) != nil { return nil }
            if s.hasSuffix(":"), !s.hasPrefix("-") { return nil }
            s = s.replacingOccurrences(of: #"^([-*+•◦▪☐○□]|\d{1,3}[.)])\s*(\[\s?\]\s*)?"#, with: "",
                                       options: .regularExpression)
            var due = ""
            if let r = s.range(of: #"@due\(([^)]*)\)"#, options: .regularExpression) {
                due = String(s[r]).dropFirst(5).dropLast().trimmingCharacters(in: .whitespaces)
            }
            s = s.replacingOccurrences(of: #"\s@[\p{L}\p{N}_-]+(\([^)]*\))?"#, with: "", options: .regularExpression)
            let raw = plain(s)
            guard !raw.isEmpty else { return nil }
            var item = understood(raw, understands: understands, today: today, calendar: calendar)
            if item.plan == nil, item.rule == nil { when(due, into: &item, today: today, calendar: calendar) }
            return item
        }
    }

    // MARK: Pieces

    private static func plain(_ s: String) -> String {
        s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func understood(_ raw: String, understands: Bool, today: Date, calendar: Calendar) -> Item {
        guard understands else { return Item(title: raw) }
        let phrase = TaskPhrase.parse(raw, today: today, calendar: calendar)
        return Item(title: phrase.title, plan: phrase.plan, rule: phrase.rule, estimate: phrase.estimate)
    }

    /// A date column: "2026-12-24", "24/12/2026", "24.12.2026", or words ("every monday",
    /// "tomorrow"). A day already past comes to today.
    private static func when(_ raw: String, into item: inout Item, today: Date, calendar: Calendar) {
        let s = raw.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty else { return }
        let start = calendar.startOfDay(for: today)
        if let day = numericDate(s, calendar: calendar) {
            if day > start { item.plan = .on(day, calendar: calendar) }
            return
        }
        // Words: read as the end of a task's title.
        let phrase = TaskPhrase.parse("x " + s, today: today, calendar: calendar)
        guard phrase.title == "x" else { return }
        item.plan = phrase.plan
        item.rule = phrase.rule
        if item.estimate == nil { item.estimate = phrase.estimate }
    }

    private static func numericDate(_ s: String, calendar: Calendar) -> Date? {
        func make(_ y: Int, _ m: Int, _ d: Int) -> Date? {
            guard (1...12).contains(m), (1...31).contains(d) else { return nil }
            let c = DateComponents(year: y < 100 ? 2000 + y : y, month: m, day: d)
            guard let date = calendar.date(from: c), calendar.component(.day, from: date) == d else { return nil }
            return date
        }
        // 2026-12-24, with or without a time after it.
        if let m = s.firstMatch(of: /^(\d{4})-(\d{1,2})-(\d{1,2})/) {
            return make(Int(m.1)!, Int(m.2)!, Int(m.3)!)
        }
        // 24/12/2026, 24.12.2026, 12/24/2026: day first unless that can't be.
        if let m = s.firstMatch(of: /^(\d{1,2})[\/.\-](\d{1,2})[\/.\-](\d{2,4})\b/) {
            let a = Int(m.1)!, b = Int(m.2)!, y = Int(m.3)!
            return b > 12 ? make(y, a, b) : make(y, b, a)
        }
        return nil
    }
}

extension FinitoStore {
    /// Where imported tasks with no day of their own go.
    enum ImportUndated: String, CaseIterable, Sendable { case today, someday }

    /// Adds the imported tasks at the end of Today (or on their day), in the file's order.
    /// Returns how many were added.
    @discardableResult
    func importTasks(_ items: [TaskImport.Item], undated: ImportUndated = .today) -> Int {
        var added = 0
        for item in items {
            guard let task = add(item.title) else { continue }
            var plan = item.plan
            if plan == nil, item.rule == nil, undated == .someday { plan = .someday }
            apply(TaskPhrase(title: item.title, plan: plan, rule: item.rule, estimate: item.estimate), to: task.id)
            added += 1
        }
        return added
    }
}
