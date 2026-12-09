import XCTest
@testable import Finito

/// "Understand dates as you type" in Danish and Italian, and in no language where it isn't meant.
@MainActor
final class TaskPhraseLanguagesTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        c.firstWeekday = 2
        return c
    }()

    /// Monday 7 December 2026, noon.
    private var today: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 12))! }

    private func parse(_ text: String) -> TaskPhrase { TaskPhrase.parse(text, today: today, calendar: calendar) }
    private func day(_ d: Int, month: Int = 12, year: Int = 2026) -> TaskPlan {
        .on(calendar.date(from: DateComponents(year: year, month: month, day: d))!, calendar: calendar)
    }

    func testDanishDays() {
        XCTAssertEqual(parse("Ring til mor i morgen"), TaskPhrase(title: "Ring til mor", plan: day(8)))
        XCTAssertEqual(parse("I morgen: ring til banken"), TaskPhrase(title: "ring til banken", plan: day(8)))
        XCTAssertEqual(parse("Køb mælk i dag"), TaskPhrase(title: "Køb mælk"))
        XCTAssertEqual(parse("Tandlæge på fredag"), TaskPhrase(title: "Tandlæge", plan: day(11)))
        // Today is Monday: "mandag" is next week's.
        XCTAssertEqual(parse("Frokost med holdet mandag"), TaskPhrase(title: "Frokost med holdet", plan: day(14)))
        XCTAssertEqual(parse("Ryd op i garagen i weekenden"), TaskPhrase(title: "Ryd op i garagen", plan: day(12)))
        XCTAssertEqual(parse("Book fly i næste uge"), TaskPhrase(title: "Book fly", plan: day(14)))
        XCTAssertEqual(parse("Lær italiensk en dag"), TaskPhrase(title: "Lær italiensk", plan: .someday))
        XCTAssertEqual(parse("Returnér pakken om 3 dage"), TaskPhrase(title: "Returnér pakken", plan: day(10)))
        XCTAssertEqual(parse("Ring til tandlægen om to uger"), TaskPhrase(title: "Ring til tandlægen", plan: day(21)))
        XCTAssertEqual(parse("Pak gaver ind senest 24. december"), TaskPhrase(title: "Pak gaver ind", plan: day(24)))
        XCTAssertEqual(parse("Forny pas den 3. marts"), TaskPhrase(title: "Forny pas", plan: day(3, month: 3, year: 2027)))
        XCTAssertEqual(parse("Betal husleje den 1."), TaskPhrase(title: "Betal husleje", plan: day(1, month: 1, year: 2027)))
    }

    func testDanishRepeatsAndEstimates() {
        XCTAssertEqual(parse("Betal husleje hver 1."), TaskPhrase(title: "Betal husleje", rule: .monthly(day: 1)))
        XCTAssertEqual(parse("Vand planter hver dag"), TaskPhrase(title: "Vand planter", rule: .daily))
        XCTAssertEqual(parse("Stand-up på hverdage"), TaskPhrase(title: "Stand-up", rule: .weekdays))
        XCTAssertEqual(parse("Svømning hver torsdag"), TaskPhrase(title: "Svømning", rule: .weekly(weekday: 5)))
        XCTAssertEqual(parse("Svømning om torsdagen"), TaskPhrase(title: "Svømning", rule: .weekly(weekday: 5)))
        XCTAssertEqual(parse("Ugeoversigt hver uge"), TaskPhrase(title: "Ugeoversigt", rule: .weekly(weekday: 2)))
        XCTAssertEqual(parse("Tjek konto hver måned"), TaskPhrase(title: "Tjek konto", rule: .monthly(day: 7)))

        XCTAssertEqual(parse("Skriv rapport 2 timer"), TaskPhrase(title: "Skriv rapport", estimate: 120))
        XCTAssertEqual(parse("Rydde op 20 min"), TaskPhrase(title: "Rydde op", estimate: 20))
        XCTAssertEqual(parse("Løb en halv time"), TaskPhrase(title: "Løb", estimate: 30))
        XCTAssertEqual(parse("Læs tager ca. halvanden time"), TaskPhrase(title: "Læs", estimate: 90))
        XCTAssertEqual(parse("Skriv rapport i morgen 1,5 t"), TaskPhrase(title: "Skriv rapport", plan: day(8), estimate: 90))
        XCTAssertEqual(parse("Yoga hver mandag 45 min"), TaskPhrase(title: "Yoga", rule: .weekly(weekday: 2), estimate: 45))
    }

    func testItalianDays() {
        XCTAssertEqual(parse("Chiamare mamma domani"), TaskPhrase(title: "Chiamare mamma", plan: day(8)))
        XCTAssertEqual(parse("Domani: chiamare la banca"), TaskPhrase(title: "chiamare la banca", plan: day(8)))
        XCTAssertEqual(parse("Comprare il latte oggi"), TaskPhrase(title: "Comprare il latte"))
        XCTAssertEqual(parse("Dentista venerdì"), TaskPhrase(title: "Dentista", plan: day(11)))
        XCTAssertEqual(parse("Dentista venerdi prossimo"), TaskPhrase(title: "Dentista", plan: day(11)))
        XCTAssertEqual(parse("Pranzo di squadra lunedì"), TaskPhrase(title: "Pranzo di squadra", plan: day(14)))
        XCTAssertEqual(parse("Sistemare il garage nel fine settimana"), TaskPhrase(title: "Sistemare il garage", plan: day(12)))
        XCTAssertEqual(parse("Prenotare i voli la settimana prossima"), TaskPhrase(title: "Prenotare i voli", plan: day(14)))
        XCTAssertEqual(parse("Imparare il danese prima o poi"), TaskPhrase(title: "Imparare il danese", plan: .someday))
        XCTAssertEqual(parse("Restituire il pacco tra 3 giorni"), TaskPhrase(title: "Restituire il pacco", plan: day(10)))
        XCTAssertEqual(parse("Visita fra due settimane"), TaskPhrase(title: "Visita", plan: day(21)))
        XCTAssertEqual(parse("Incartare i regali entro il 24 dicembre"), TaskPhrase(title: "Incartare i regali", plan: day(24)))
        XCTAssertEqual(parse("Rinnovare il passaporto il 3 marzo"),
                       TaskPhrase(title: "Rinnovare il passaporto", plan: day(3, month: 3, year: 2027)))
        XCTAssertEqual(parse("Pagare l'affitto il 1"), TaskPhrase(title: "Pagare l'affitto", plan: day(1, month: 1, year: 2027)))
    }

    func testItalianRepeatsAndEstimates() {
        XCTAssertEqual(parse("Pagare l'affitto ogni 1 del mese"), TaskPhrase(title: "Pagare l'affitto", rule: .monthly(day: 1)))
        XCTAssertEqual(parse("Annaffiare le piante ogni giorno"), TaskPhrase(title: "Annaffiare le piante", rule: .daily))
        XCTAssertEqual(parse("Riunione nei giorni feriali"), TaskPhrase(title: "Riunione", rule: .weekdays))
        XCTAssertEqual(parse("Nuoto ogni giovedì"), TaskPhrase(title: "Nuoto", rule: .weekly(weekday: 5)))
        XCTAssertEqual(parse("Nuoto il giovedì"), TaskPhrase(title: "Nuoto", rule: .weekly(weekday: 5)))
        XCTAssertEqual(parse("Riepilogo ogni settimana"), TaskPhrase(title: "Riepilogo", rule: .weekly(weekday: 2)))
        XCTAssertEqual(parse("Controllare il conto ogni mese"), TaskPhrase(title: "Controllare il conto", rule: .monthly(day: 7)))

        XCTAssertEqual(parse("Scrivere il report 2 ore"), TaskPhrase(title: "Scrivere il report", estimate: 120))
        XCTAssertEqual(parse("Riordinare per 20 minuti"), TaskPhrase(title: "Riordinare", estimate: 20))
        XCTAssertEqual(parse("Correre mezz'ora"), TaskPhrase(title: "Correre", estimate: 30))
        XCTAssertEqual(parse("Leggere un'ora e mezza"), TaskPhrase(title: "Leggere", estimate: 90))
        XCTAssertEqual(parse("Yoga ogni lunedì 45 min"), TaskPhrase(title: "Yoga", rule: .weekly(weekday: 2), estimate: 45))
    }

    /// One language's words don't take bites out of titles written in another.
    func testTitlesStayWhole() {
        for title in ["Read 1984", "Email the man", "Set up the printer", "Fix the den", "Plan Italian dinner",
                      "Lunch with Domenico", "Mar-a-Lago trip", "Om", "Domani", "Call Tor about the boat"] {
            XCTAssertEqual(parse(title), TaskPhrase(title: title), title)
        }
    }
}
