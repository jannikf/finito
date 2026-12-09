import Foundation

/// The words `TaskPhrase` reads, in each language Finito speaks. Every language is tried,
/// whatever the phone is set to: people type the way they talk, and a Dane may well write
/// "call mum tomorrow". Patterns are case-insensitive regular expressions, without groups
/// unless a comment says which ones are read.
struct PhraseWords: Sendable {
    // Estimates.
    /// Said before a length ("for about", "tager ca.", "per circa"), and taken off with it.
    let estimateLead: String
    let halfHour: String
    let hour: String
    let hourAndAHalf: String
    /// A length's unit, after its number; units starting with one of `hourUnits` are hours.
    let units: String
    let hourUnits: [String]

    // Repeats.
    let daily: String
    let weekdays: String
    /// "every Monday": the weekday is any non-empty group.
    let everyWeekday: String
    let weekly: String
    /// "every 1st": the day of the month is the first non-empty group.
    let monthlyOnDay: String
    let monthly: String

    // Days.
    let today: String
    let tomorrow: String
    let someday: String
    let nextWeek: String
    let weekend: String
    /// "in 3 days": groups are the number (digits or one of `numberWords`) and the unit;
    /// units starting with one of `weekUnits` are weeks.
    let inSomeDays: String
    let numberWords: [String: Int]
    let weekUnits: [String]
    /// "on Friday": the weekday is any non-empty group.
    let onWeekday: String
    /// "on the 15th": the day of the month is the first group.
    let onDayOfMonth: String
    /// "24 December", "Dec 24": groups are day, month, month, day (one pair is set).
    let date: String
    /// "Tomorrow: call the bank": groups are the day word and the rest.
    let leadingDay: String
    /// Whether the leading word (lowercased) means tomorrow rather than today.
    let leadingTomorrow: [String]

    /// Sunday first, as `Calendar` numbers them; matched on their first three letters.
    let weekdayNames: [String]
    /// January first; matched on their first three letters.
    let monthNames: [String]
    /// Left dangling once a phrase is taken off ("by", "på", "entro"): they go too.
    let danglers: Set<String>

    func weekday(_ word: String) -> Int? {
        let w = word.lowercased().prefix(3)
        return weekdayNames.firstIndex { $0.hasPrefix(w) }.map { $0 + 1 }
    }

    func month(_ word: String) -> Int? {
        let w = word.lowercased().prefix(3)
        return monthNames.firstIndex { $0.hasPrefix(w) }.map { $0 + 1 }
    }

    static let all: [PhraseWords] = [.english, .danish, .italian]
}

extension PhraseWords {
    static let english: PhraseWords = {
        let weekday = "(sun|mon|tue|tues|wed|thu|thur|thurs|fri|sat)(?:day|nesday|rsday|urday|sday)?"
        let fullWeekday = "(sunday|monday|tuesday|wednesday|thursday|friday|saturday)"
        let months = "(january|february|march|april|may|june|july|august|september|october|november|december|"
            + "jan|feb|mar|apr|jun|jul|aug|sep|sept|oct|nov|dec)\\.?"
        return PhraseWords(
            estimateLead: "(?:(?:takes|taking|will\\s+take)\\s+)?(?:for\\s+)?(?:about\\s+|around\\s+|roughly\\s+|~\\s*)?",
            halfHour: "half\\s+an?\\s+hour",
            hour: "an?\\s+hour",
            hourAndAHalf: "an?\\s+hour\\s+and\\s+a\\s+half",
            units: "(m|min|mins|minutes?|h|hr|hrs|hours?)",
            hourUnits: ["h"],
            daily: "every\\s*day|daily|each\\s+day",
            weekdays: "every\\s+(?:week\\s?day|work\\s?day)|(?:on\\s+)?weekdays",
            everyWeekday: "(?:every|each)\\s+" + weekday + "s?|(?:on\\s+)?" + fullWeekday + "s",
            weekly: "every\\s+week|weekly",
            monthlyOnDay: "every\\s+(?:month\\s+on\\s+the\\s+)?(\\d{1,2})(?:st|nd|rd|th)?(?:\\s+of\\s+(?:the|every)\\s+month)?"
                + "|on\\s+the\\s+(\\d{1,2})(?:st|nd|rd|th)?\\s+of\\s+every\\s+month",
            monthly: "every\\s+month|monthly",
            today: "today|tonight|this\\s+(?:morning|afternoon|evening)",
            tomorrow: "tomorrow|tmrw",
            someday: "some\\s?day|eventually|sometime|at\\s+some\\s+point|whenever|one\\s+of\\s+these\\s+days",
            nextWeek: "next\\s+week",
            weekend: "(?:this|on\\s+the|at\\s+the|over\\s+the)\\s+weekend",
            inSomeDays: "in\\s+(\\d{1,3}|a|one|two|three)\\s+(days?|weeks?)",
            numberWords: ["a": 1, "one": 1, "two": 2, "three": 3],
            weekUnits: ["w"],
            onWeekday: "(?:on|next|this)\\s+" + weekday + "|" + fullWeekday,
            onDayOfMonth: "on\\s+the\\s+(\\d{1,2})(?:st|nd|rd|th)",
            date: "(?:on\\s+)?(?:the\\s+)?(?:(\\d{1,2})(?:st|nd|rd|th)?\\s+(?:of\\s+)?" + months
                + "|" + months + "\\s+(?:the\\s+)?(\\d{1,2})(?:st|nd|rd|th)?)",
            leadingDay: "^(today|tomorrow)\\s*[:,-]?\\s+(.+)$",
            leadingTomorrow: ["tomorrow"],
            weekdayNames: ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"],
            monthNames: ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"],
            danglers: ["on", "by", "at", "for", "due", ",", "-", "–"])
    }()

    /// "Ring til mor i morgen", "betal husleje hver 1.", "skriv rapport 2 timer".
    static let danish: PhraseWords = {
        let weekday = "(søn|man|tirs|tir|ons|tors|tor|fre|lør)(?:dag)?"
        let fullWeekday = "(søndag|mandag|tirsdag|onsdag|torsdag|fredag|lørdag)"
        let months = "(januar|februar|marts|april|maj|juni|juli|august|september|oktober|november|december|"
            + "jan|feb|mar|apr|jun|jul|aug|sep|sept|okt|nov|dec)\\.?"
        return PhraseWords(
            estimateLead: "(?:(?:tager|varer)\\s+)?(?:i\\s+)?(?:ca\\.?\\s+|cirka\\s+|omkring\\s+|~\\s*)?",
            halfHour: "en\\s+halv\\s+time",
            hour: "en\\s+time",
            hourAndAHalf: "halvanden\\s+time",
            units: "(m|min|minut|minutter|t|time|timer)",
            hourUnits: ["t"],
            daily: "hver\\s+dag|dagligt|alle\\s+dage",
            weekdays: "(?:på\\s+|alle\\s+|hver\\s+)hverdage?",
            everyWeekday: "(?:hver|om)\\s+" + fullWeekday + "(?:en)?|(?:hver)\\s+" + weekday,
            weekly: "hver\\s+uge|ugentligt",
            monthlyOnDay: "hver\\s+(\\d{1,2})\\.?(?:\\s+i\\s+måneden)?|(?:den|d\\.)\\s+(\\d{1,2})\\.?\\s+(?:i\\s+)?hver\\s+måned",
            monthly: "hver\\s+måned|månedligt",
            today: "i\\s?dag|i\\s+aften|i\\s+formiddag|i\\s+eftermiddag",
            tomorrow: "i\\s?morgen",
            someday: "en\\s+(?:skønne\\s+)?dag|engang|på\\s+et\\s+tidspunkt|en\\s+gang\\s+imellem",
            nextWeek: "(?:i\\s+)?næste\\s+uge",
            weekend: "(?:i|til|denne|nu\\s+i)\\s+weekend(?:en)?",
            inSomeDays: "om\\s+(\\d{1,3}|en|et|én|to|tre)\\s+(dage?|uger?)",
            numberWords: ["en": 1, "et": 1, "én": 1, "to": 2, "tre": 3],
            weekUnits: ["u"],
            onWeekday: "(?:på|næste|nu\\s+på|på\\s+næste)\\s+" + weekday + "|" + fullWeekday,
            onDayOfMonth: "(?:den|d\\.)\\s+(\\d{1,2})\\.?",
            date: "(?:den\\s+|d\\.\\s*)?(?:(\\d{1,2})\\.?\\s+" + months + "|" + months + "\\s+(\\d{1,2})\\.?)",
            leadingDay: "^(i\\s?dag|i\\s?morgen)\\s*[:,-]?\\s+(.+)$",
            leadingTomorrow: ["i morgen", "imorgen"],
            weekdayNames: ["søndag", "mandag", "tirsdag", "onsdag", "torsdag", "fredag", "lørdag"],
            monthNames: ["jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec"],
            danglers: ["på", "til", "inden", "senest", "kl", "kl.", ",", "-", "–"])
    }()

    /// "Chiamare mamma domani", "pagare l'affitto ogni 1", "scrivere il report 2 ore".
    static let italian: PhraseWords = {
        let weekday = "(dom|lun|mar|mer|gio|ven|sab)(?:enica|edì|edi|tedì|tedi|coledì|coledi|vedì|vedi|erdì|erdi|ato)?"
        let fullWeekday = "(domenica|luned[iì]|marted[iì]|mercoled[iì]|gioved[iì]|venerd[iì]|sabato)"
        let months = "(gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre|"
            + "gen|feb|mar|apr|mag|giu|lug|ago|set|ott|nov|dic)\\.?"
        return PhraseWords(
            estimateLead: "(?:(?:ci\\s+vuole|ci\\s+vogliono|dura)\\s+)?(?:per\\s+)?(?:circa\\s+|tipo\\s+|~\\s*)?",
            halfHour: "mezz['’]?\\s?ora|mezza\\s+ora",
            hour: "un['’]\\s?ora|una\\s+ora",
            hourAndAHalf: "un['’]\\s?ora\\s+e\\s+mezz[ao]|una\\s+ora\\s+e\\s+mezz[ao]",
            units: "(m|min|minuti|minuto|h|ora|ore)",
            hourUnits: ["h", "o"],
            daily: "ogni\\s+giorno|tutti\\s+i\\s+giorni|quotidianamente",
            weekdays: "(?:nei|tutti\\s+i)\\s+giorni\\s+feriali|ogni\\s+giorno\\s+feriale|dal\\s+luned[iì]\\s+al\\s+venerd[iì]",
            everyWeekday: "(?:ogni|tutti\\s+i|tutte\\s+le)\\s+" + weekday + "|(?:il|la)\\s+" + fullWeekday,
            weekly: "ogni\\s+settimana|settimanalmente",
            monthlyOnDay: "ogni\\s+(\\d{1,2})(?:\\s+del\\s+mese)?|il\\s+(\\d{1,2})\\s+di\\s+ogni\\s+mese",
            monthly: "ogni\\s+mese|mensilmente",
            today: "oggi|stasera|stamattina|stamani|oggi\\s+pomeriggio",
            tomorrow: "domani",
            someday: "un\\s+giorno|prima\\s+o\\s+poi|qualche\\s+volta|quando\\s+capita",
            nextWeek: "(?:la\\s+)?settimana\\s+prossima|(?:la\\s+)?prossima\\s+settimana",
            weekend: "(?:questo|nel|per\\s+il|il)\\s+(?:fine\\s+settimana|weekend)",
            inSomeDays: "(?:tra|fra)\\s+(\\d{1,3}|un|uno|una|due|tre)\\s+(giorni|giorno|settimane|settimana)",
            numberWords: ["un": 1, "uno": 1, "una": 1, "due": 2, "tre": 3],
            weekUnits: ["s"],
            onWeekday: "(?:questo|prossimo|questa|prossima)\\s+" + weekday + "|" + fullWeekday + "(?:\\s+prossim[oa])?",
            onDayOfMonth: "il\\s+(\\d{1,2})",
            date: "(?:il\\s+)?(?:(\\d{1,2})\\s+" + months + "|" + months + "\\s+(\\d{1,2}))",
            leadingDay: "^(oggi|domani)\\s*[:,-]?\\s+(.+)$",
            leadingTomorrow: ["domani"],
            weekdayNames: ["domenica", "lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato"],
            monthNames: ["gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic"],
            danglers: ["per", "entro", "il", "di", "a", ",", "-", "–"])
    }()
}
