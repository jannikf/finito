import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple's on-device language model, for typed tasks whose timing the rules in `TaskPhrase`
/// didn't catch ("dentist the tuesday after next", "renew passport before christmas"). The
/// task goes on the list at once as typed; if the model finds a day, a repeat or a length in
/// it, the task is tidied a moment later. Nothing leaves the device. Where the model isn't
/// available (older systems, Apple Intelligence off), only the rules are used.
@MainActor
enum PhraseModel {
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability { return true }
        }
        #endif
        return false
    }

    /// Whether the words seem to say something about when, how often or how long.
    static func worthAsking(_ text: String) -> Bool {
        let cues = "\\b(every|each|next|after|before|until|by|end of|weekend|week|month|year|morning|afternoon|evening|"
            + "tonight|noon|midnight|minutes?|hours?|days?|christmas|new year|easter|birthday|"
            + "jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec|"
            + "mon|tue|wed|thu|fri|sat|sun|\\d{1,2}(st|nd|rd|th)|"
            // Danish.
            + "hver|næste|efter|før|inden|senest|uge|måned|år|morgen|aften|minutter|timer?|dage?|jul|påske|fødselsdag|"
            + "maj|okt|mandag|tirs|onsdag|tors|fredag|lør|søndag|\\d{1,2}\\.|"
            // Italian.
            + "ogni|prossim[oa]|dopo|prima|entro|settimana|mese|anno|mattina|pomeriggio|stasera|minuti|giorni|"
            + "natale|pasqua|compleanno|gen|giu|lug|ago|ott|dic|lun|mer|gio|ven|sab|domenica)"
        return text.range(of: cues, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// What the model makes of the words, or nil if it can't say (or isn't there).
    static func understand(_ text: String, today: Date, calendar: Calendar) async -> TaskPhrase? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *), isAvailable {
            return await ask(text, today: today, calendar: calendar)
        }
        #endif
        return nil
    }

    #if canImport(FoundationModels)
    @available(iOS 26.0, macOS 26.0, *)
    private static func ask(_ text: String, today: Date, calendar: Calendar) async -> TaskPhrase? {
        let date = today.formatted(.dateTime.weekday(.wide).day().month(.wide).year())
        let session = LanguageModelSession(instructions: """
            You read one to-do item as a person typed it. Split off any words about which day it \
            is for, how often it repeats and how long it takes; the title keeps the rest of the \
            words. Name the day the way it is said; do not work out dates. Today is \(date). \
            Christmas is December 25, Christmas Eve December 24, New Year's Day January 1. A \
            task said to be before a day is for that day.
            """)
        guard let reply = try? await session.respond(to: text, generating: ModelPhrase.self).content else { return nil }
        return reply.phrase(today: today, calendar: calendar, typed: text)
    }
    #endif
}

#if canImport(FoundationModels)
/// What the model is asked to fill in. It names the parts of a day as they're said; the dates
/// are worked out here, as it's unreliable at that. Each part is kept only if the typed words
/// bear it out.
@available(iOS 26.0, macOS 26.0, *)
@Generable
struct ModelPhrase {
    @Guide(description: "The task itself, with the words about when, how often or how long left out")
    var title: String
    @Guide(description: "For a day said as in some days or weeks: how many days from today; otherwise 0")
    var inDays: Int
    @Guide(description: "A day of the week, if one is said", .anyOf(["none", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]))
    var weekday: String
    @Guide(description: "For a weekday: true when it says the one after next, or next week's")
    var weekAfter: Bool
    @Guide(description: "A day of the month, if one is said, 1 to 31; otherwise 0")
    var dayOfMonth: Int
    @Guide(description: "A month, if one is said or meant by a holiday, 1 to 12; otherwise 0")
    var month: Int
    @Guide(description: "How often it repeats, only if the words say so", .anyOf(["never", "daily", "weekdays", "weekly", "monthly"]))
    var repeats: String
    @Guide(description: "Minutes it takes, when said; otherwise 0")
    var minutes: Int

    func phrase(today: Date, calendar: Calendar, typed: String) -> TaskPhrase? {
        let title = title.trimmingCharacters(in: CharacterSet(charactersIn: " ,.;:-–—").union(.whitespacesAndNewlines))
        // The title must be cut down from what was typed, not made up.
        let typedWords = Set(typed.lowercased().split { !$0.isLetter && !$0.isNumber })
        let titleWords = title.lowercased().split { !$0.isLetter && !$0.isNumber }
        guard !titleWords.isEmpty, titleWords.allSatisfy({ typedWords.contains($0) }) else { return nil }
        func says(_ pattern: String) -> Bool {
            typed.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
        }
        var phrase = TaskPhrase(title: title)
        let start = calendar.startOfDay(for: today)
        let days = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
        if let w = days.firstIndex(of: weekday), PhraseWords.all.contains(where: { says(String($0.weekdayNames[w].prefix(3))) }) {
            let first = TaskPhrase.next(weekday: w + 1, after: start, calendar: calendar, allowingToday: false)
            phrase.plan = .on(weekAfter ? calendar.date(byAdding: .day, value: 7, to: first) ?? first : first, calendar: calendar)
        } else if (1...31).contains(dayOfMonth), says("\\b\\d{1,2}") || (1...12).contains(month) {
            var c = calendar.dateComponents([.year, .month], from: start)
            if (1...12).contains(month) { c.month = month }
            c.day = dayOfMonth
            if var date = calendar.date(from: c) {
                if date <= start {
                    date = calendar.date(byAdding: (1...12).contains(month) ? .year : .month, value: 1, to: date) ?? date
                }
                phrase.plan = .on(date, calendar: calendar)
            }
        } else if (1...366).contains(inDays), says("\\b(in|om|tra|fra)\\b"),
                  let day = calendar.date(byAdding: .day, value: inDays, to: start) {
            phrase.plan = .on(day, calendar: calendar)
        }
        // "Every other day" has no repeat to match it: better none than daily.
        if says("\\b(every|each|daily|weekly|monthly|weekdays|hver|dagligt|ugentligt|månedligt|hverdage|ogni|tutti|quotidianamente|settimanalmente|mensilmente|feriali)\\b"),
           !says("\\b(every\\s+(other|second|few|couple|\\d)|hver\\s+(anden|tredje|\\d)|ogni\\s+(due|tre|\\d))") {
            switch repeats {
            case "daily": phrase.rule = .daily
            case "weekdays": phrase.rule = .weekdays
            case "weekly":
                let w = days.firstIndex(of: weekday).map { $0 + 1 } ?? calendar.component(.weekday, from: start)
                phrase.rule = .weekly(weekday: w)
                phrase.plan = nil
            case "monthly":
                phrase.rule = .monthly(day: (1...31).contains(dayOfMonth) ? dayOfMonth : calendar.component(.day, from: start))
                phrase.plan = nil
            default: break
            }
        }
        if (1...(12 * 60)).contains(minutes), says("\\b(hours?|hrs?|minutes?|mins?|timer?|minutter|ore|ora|minuti|\\d+\\s?[hmt])\\b") {
            phrase.estimate = minutes
        }
        return phrase.understoodSomething ? phrase : nil
    }
}
#endif

extension FinitoStore {
    /// Adds the task as typed, then, if the rules understood nothing but the words seem to
    /// say something, asks the on-device model and tidies the task with what it finds.
    /// `onRefined` hears the sentence to announce.
    @discardableResult
    func addTypedAsking(_ raw: String, after anchor: UUID? = nil, understands: Bool,
                        onRefined: @escaping @MainActor (String) -> Void = { _ in }) -> (task: TaskItem, phrase: TaskPhrase)? {
        guard let added = addTyped(raw, after: anchor, understands: understands) else { return nil }
        guard understands, !added.phrase.understoodSomething, PhraseModel.isAvailable, PhraseModel.worthAsking(raw) else {
            return added
        }
        let id = added.task.id, title = added.task.title
        Task { @MainActor in
            guard let phrase = await PhraseModel.understand(raw, today: now(), calendar: calendar),
                  // Renamed, finished or deleted meanwhile: leave it be.
                  task(id)?.title == title else { return }
            rename(id, to: phrase.title)
            apply(phrase, to: id)
            if let updated = task(id) ?? laterTask(id) { onRefined(addedSentence(updated, phrase)) }
        }
        return added
    }
}
