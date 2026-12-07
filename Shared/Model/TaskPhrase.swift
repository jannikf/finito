import Foundation

/// What a typed task says beyond its title: "call mum tomorrow", "pay rent every 1st",
/// "write report for 2 hours". The words are read off the end (and "today"/"tomorrow" off the
/// start) and become the task's plan, repeat and estimate; the rest is the title. Only what
/// is plainly meant is taken: a title is never emptied, and "Read 1984" stays as it is.
struct TaskPhrase: Equatable, Sendable {
    var title: String
    var plan: TaskPlan?
    var rule: RepeatRule?
    var estimate: Int?

    var understoodSomething: Bool { plan != nil || rule != nil || estimate != nil }

    static func parse(_ raw: String, today: Date, calendar: Calendar) -> TaskPhrase {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        var phrase = TaskPhrase(title: text)
        var saidToday = false
        // Each pass takes one phrase off the end; they can come in any order, in any of the
        // languages.
        for _ in 0..<4 {
            var took = false
            for words in PhraseWords.all {
                if phrase.estimate == nil, let (minutes, rest) = estimate(in: text, words) {
                    phrase.estimate = minutes
                    text = rest
                    took = true
                }
                if phrase.rule == nil, let (rule, rest) = repeatRule(in: text, words, today: today, calendar: calendar) {
                    phrase.rule = rule
                    text = rest
                    took = true
                }
                if phrase.plan == nil, !saidToday, let (plan, rest) = day(in: text, words, today: today, calendar: calendar) {
                    if let plan { phrase.plan = plan } else { saidToday = true }
                    text = rest
                    took = true
                }
            }
            if !took { break }
        }
        // "Tomorrow: call the bank", "today buy milk".
        for words in PhraseWords.all where phrase.plan == nil && !saidToday {
            if let (plan, rest) = leadingDay(in: text, words, today: today, calendar: calendar) {
                if let plan { phrase.plan = plan } else { saidToday = true }
                text = rest
            }
        }
        phrase.title = text
        return phrase
    }

    // MARK: The pieces

    /// Takes `pattern` (which must end the text) off the end, with any "on"/"at"/","/"-"
    /// before it, if a title is left. Returns the match's groups and what's left.
    private static func trailing(_ pattern: String, in text: String, _ words: PhraseWords) -> ([String], String)? {
        guard let regex = try? NSRegularExpression(pattern: "(?:[\\s,;–—-]+|^)(?:" + pattern + ")[\\s.!]*$",
                                                   options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        guard let m = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        var rest = ns.substring(to: m.range.location).trimmingCharacters(in: .whitespaces)
        // A dangling "on", "by", "at" or comma left behind goes too.
        while let last = rest.split(separator: " ").last, words.danglers.contains(last.lowercased()) {
            rest = String(rest.dropLast(last.count)).trimmingCharacters(in: .whitespaces)
        }
        rest = rest.trimmingCharacters(in: CharacterSet(charactersIn: " ,;-–—"))
        guard rest.rangeOfCharacter(from: .letters) != nil || rest.rangeOfCharacter(from: .decimalDigits) != nil else {
            return nil
        }
        let groups = (1..<m.numberOfRanges).map { i -> String in
            let r = m.range(at: i)
            return r.location == NSNotFound ? "" : ns.substring(with: r)
        }
        return (groups, rest)
    }

    private static func estimate(in text: String, _ words: PhraseWords) -> (Int, String)? {
        let lead = words.estimateLead
        if let (_, rest) = trailing(lead + "(?:" + words.halfHour + ")", in: text, words) { return (30, rest) }
        if let (_, rest) = trailing(lead + "(?:" + words.hour + ")", in: text, words) { return (60, rest) }
        if let (_, rest) = trailing(lead + "(?:" + words.hourAndAHalf + ")", in: text, words) { return (90, rest) }
        guard let (g, rest) = trailing(lead + "(\\d{1,3}(?:[.,]\\d)?)\\s*" + words.units, in: text, words),
              let number = Double(g[0].replacingOccurrences(of: ",", with: ".")) else { return nil }
        let inHours = words.hourUnits.contains { g[1].lowercased().hasPrefix($0) }
        let minutes = Int((inHours ? number * 60 : number).rounded())
        guard (1...(12 * 60)).contains(minutes) else { return nil }
        return (minutes, rest)
    }

    private static func repeatRule(in text: String, _ words: PhraseWords, today: Date, calendar: Calendar) -> (RepeatRule, String)? {
        if let (_, rest) = trailing(words.daily, in: text, words) { return (.daily, rest) }
        if let (_, rest) = trailing(words.weekdays, in: text, words) { return (.weekdays, rest) }
        if let (g, rest) = trailing(words.everyWeekday, in: text, words),
           let day = words.weekday(g.first { !$0.isEmpty } ?? "") {
            return (.weekly(weekday: day), rest)
        }
        if let (_, rest) = trailing(words.weekly, in: text, words) {
            return (.weekly(weekday: calendar.component(.weekday, from: today)), rest)
        }
        if let (g, rest) = trailing(words.monthlyOnDay, in: text, words),
           let day = g.lazy.compactMap({ Int($0) }).first, (1...31).contains(day) {
            return (.monthly(day: day), rest)
        }
        if let (_, rest) = trailing(words.monthly, in: text, words) {
            return (.monthly(day: calendar.component(.day, from: today)), rest)
        }
        return nil
    }

    /// A day: nil inside means "today", which only needs taking off the title.
    private static func day(in text: String, _ words: PhraseWords, today: Date, calendar: Calendar) -> (TaskPlan?, String)? {
        let start = calendar.startOfDay(for: today)
        func plus(_ days: Int) -> TaskPlan { .on(calendar.date(byAdding: .day, value: days, to: start) ?? start, calendar: calendar) }
        if let (_, rest) = trailing(words.today, in: text, words) { return (nil, rest) }
        if let (_, rest) = trailing(words.tomorrow, in: text, words) { return (plus(1), rest) }
        if let (_, rest) = trailing(words.someday, in: text, words) { return (.someday, rest) }
        if let (_, rest) = trailing(words.nextWeek, in: text, words) {
            return (.nextWeek(calendar: calendar, today: start), rest)
        }
        if let (_, rest) = trailing(words.weekend, in: text, words) {
            return (.on(next(weekday: 7, after: start, calendar: calendar, allowingToday: true), calendar: calendar), rest)
        }
        if let (g, rest) = trailing(words.inSomeDays, in: text, words) {
            let n = Int(g[0]) ?? words.numberWords[g[0].lowercased()] ?? 1
            let inWeeks = words.weekUnits.contains { g[1].lowercased().hasPrefix($0) }
            return (plus(inWeeks ? n * 7 : n), rest)
        }
        if let (g, rest) = trailing(words.onWeekday, in: text, words),
           let wanted = words.weekday(g.first { !$0.isEmpty } ?? "") {
            return (.on(next(weekday: wanted, after: start, calendar: calendar, allowingToday: false), calendar: calendar), rest)
        }
        // "On the 15th": the next 15th.
        if let (g, rest) = trailing(words.onDayOfMonth, in: text, words), let wanted = Int(g[0]),
           (1...31).contains(wanted) {
            let due = RepeatRule.monthly(day: wanted).nextDue(onOrAfter: start, calendar: calendar)
            return (due <= start ? nil : .on(due, calendar: calendar), rest)
        }
        return date(in: text, words, today: start, calendar: calendar)
    }

    private static func leadingDay(in text: String, _ words: PhraseWords, today: Date, calendar: Calendar) -> (TaskPlan?, String)? {
        guard let regex = try? NSRegularExpression(pattern: words.leadingDay, options: [.caseInsensitive]),
              let m = regex.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)) else {
            return nil
        }
        let ns = text as NSString
        let word = ns.substring(with: m.range(at: 1)).lowercased()
        let rest = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespaces)
        guard words.leadingTomorrow.contains(word) else { return (nil, rest) }
        let start = calendar.startOfDay(for: today)
        return (.on(calendar.date(byAdding: .day, value: 1, to: start) ?? start, calendar: calendar), rest)
    }

    /// "Dec 24", "24 December", "on the 3rd of March": a date at the end. Not a bare number
    /// ("Read 1984"), and not a time of day alone.
    private static func date(in text: String, _ words: PhraseWords, today: Date, calendar: Calendar) -> (TaskPlan?, String)? {
        guard let (g, rest) = trailing(words.date, in: text, words) else { return nil }
        let day = Int(g[0]) ?? Int(g[3]) ?? 0
        guard let month = words.month(g[1].isEmpty ? g[2] : g[1]), (1...31).contains(day) else { return nil }
        var c = calendar.dateComponents([.year], from: today)
        c.month = month
        c.day = day
        guard var date = calendar.date(from: c) else { return nil }
        // A date already past this year means next year's.
        if date < today, let next = calendar.date(byAdding: .year, value: 1, to: date) { date = next }
        return (date <= today ? nil : .on(date, calendar: calendar), rest)
    }

    /// The next `weekday` after `day` (or `day` itself, if allowed and it is one).
    static func next(weekday: Int, after day: Date, calendar: Calendar, allowingToday: Bool) -> Date {
        if allowingToday, calendar.component(.weekday, from: day) == weekday { return day }
        return calendar.nextDate(after: day, matching: DateComponents(weekday: weekday), matchingPolicy: .nextTime)
            .map { calendar.startOfDay(for: $0) } ?? day
    }
}

extension RepeatRule {
    /// The first day on or after `day` that a copy is due.
    func nextDue(onOrAfter day: Date, calendar: Calendar) -> Date {
        var d = calendar.startOfDay(for: day)
        for _ in 0..<62 {
            if isDue(on: d, calendar: calendar) { return d }
            d = calendar.date(byAdding: .day, value: 1, to: d) ?? d
        }
        return d
    }
}
