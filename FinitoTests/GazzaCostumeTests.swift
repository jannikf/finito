import XCTest
@testable import Finito

@MainActor
final class GazzaCostumeTests: XCTestCase {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return c
    }()

    private func on(_ y: Int, _ m: Int, _ d: Int) -> GazzaCostume? {
        GazzaCostume.on(calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!, calendar: calendar)
    }

    func testEasterSundays() {
        let known = [(2024, 3, 31), (2025, 4, 20), (2026, 4, 5), (2027, 3, 28), (2038, 4, 25)]
        for (y, m, d) in known {
            XCTAssertEqual(GazzaCostume.easterSunday(y, calendar: calendar),
                           calendar.date(from: DateComponents(year: y, month: m, day: d)), "\(y)")
        }
    }

    func testTheSeasons() {
        XCTAssertEqual(on(2026, 12, 7), .christmas)
        XCTAssertEqual(on(2026, 12, 26), .christmas)
        XCTAssertNil(on(2026, 12, 27))
        XCTAssertEqual(on(2026, 12, 31), .newYear)
        XCTAssertEqual(on(2027, 1, 1), .newYear)
        XCTAssertNil(on(2027, 1, 2))
        XCTAssertEqual(on(2026, 10, 31), .halloween)
        XCTAssertEqual(on(2027, 2, 14), .valentine)
        // Easter 2026 is 5 April: Good Friday to Easter Monday.
        XCTAssertNil(on(2026, 4, 2))
        XCTAssertEqual(on(2026, 4, 3), .easter)
        XCTAssertEqual(on(2026, 4, 6), .easter)
        // Shrove Tuesday 2026 is 17 February; the carnival is the ten days to it.
        XCTAssertEqual(on(2026, 2, 8), .carnevale)
        XCTAssertEqual(on(2026, 2, 17), .carnevale)
        XCTAssertNil(on(2026, 2, 18))
        XCTAssertNil(on(2026, 6, 15))
    }

    func testAMissingCostumeKeepsTheUsualPicture() {
        let defaults = UserDefaults(suiteName: "GazzaCostumeTests")!
        defaults.removePersistentDomain(forName: "GazzaCostumeTests")
        let christmas = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7))!
        // A picture with a Christmas costume wears it; one without keeps the usual picture.
        XCTAssertEqual(GazzaWardrobe.asset("GazzaCleared", on: christmas, calendar: calendar, defaults: defaults), "GazzaCleared-christmas")
        XCTAssertEqual(GazzaWardrobe.asset("GazzaWelcomeBow", on: christmas, calendar: calendar, defaults: defaults), "GazzaWelcomeBow")
        // And none out of season, or with costumes turned off.
        let june = calendar.date(from: DateComponents(year: 2026, month: 6, day: 7))!
        XCTAssertEqual(GazzaWardrobe.asset("GazzaCleared", on: june, calendar: calendar, defaults: defaults), "GazzaCleared")
        defaults.set(false, forKey: SettingsKey.seasonalCostumes)
        XCTAssertEqual(GazzaWardrobe.asset("GazzaCleared", on: christmas, calendar: calendar, defaults: defaults), "GazzaCleared")
        defaults.set("halloween", forKey: GazzaWardrobe.overrideKey)
        XCTAssertEqual(GazzaWardrobe.costume(on: christmas, calendar: calendar, defaults: defaults), .halloween)
        defaults.set("none", forKey: GazzaWardrobe.overrideKey)
        XCTAssertNil(GazzaWardrobe.costume(on: christmas, calendar: calendar, defaults: defaults))
        XCTAssertEqual(GazzaCostume.christmas.asset("GazzaCleared"), "GazzaCleared-christmas")
    }
}
