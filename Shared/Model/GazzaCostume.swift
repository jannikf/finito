import Foundation
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Gazza's seasonal costumes. Each season has its days; while one is on, every picture of
/// Gazza looks for its costumed version, "<picture>-<season>" in the asset catalogue
/// ("GazzaCleared-christmas"), and keeps the usual one where there isn't any. So costumes
/// arrive one picture at a time, with no code to change: see docs/gazza-costumes.md.
enum GazzaCostume: String, CaseIterable, Sendable {
    /// The ten days of Venice's carnival, up to Shrove Tuesday.
    case carnevale
    case valentine
    /// Good Friday to Easter Monday.
    case easter
    /// The last week of October.
    case halloween
    /// 1 to 26 December.
    case christmas
    /// New Year's Eve and New Year's Day.
    case newYear = "newyear"

    /// The costume for the day, if it's in a season.
    static func on(_ date: Date, calendar: Calendar) -> GazzaCostume? {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = c.year, let month = c.month, let day = c.day else { return nil }
        switch (month, day) {
        case (12, 31), (1, 1): return .newYear
        case (12, 1...26): return .christmas
        case (10, 25...31): return .halloween
        case (2, 14): return .valentine
        default: break
        }
        let start = calendar.startOfDay(for: date)
        guard let easter = easterSunday(year, calendar: calendar),
              let daysFromEaster = calendar.dateComponents([.day], from: easter, to: start).day else { return nil }
        if (-2...1).contains(daysFromEaster) { return .easter }
        // Shrove Tuesday is 47 days before Easter; the carnival is the ten days to it.
        if (-56...(-47)).contains(daysFromEaster) { return .carnevale }
        return nil
    }

    /// Easter Sunday in the Gregorian calendar (the anonymous Gregorian algorithm).
    static func easterSunday(_ year: Int, calendar: Calendar) -> Date? {
        let a = year % 19, b = year / 100, c = year % 100
        let d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = (h + l - 7 * m + 114) % 31 + 1
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    /// The costumed picture's name.
    func asset(_ base: String) -> String { "\(base)-\(rawValue)" }
}

/// Which picture to draw for Gazza today.
@MainActor
enum GazzaWardrobe {
    /// Tests and screenshots: `-gazzaCostume christmas` dresses him whatever the date;
    /// `-gazzaCostume none` keeps him as he is.
    static let overrideKey = "gazzaCostume"

    /// The picture to draw for `base`: today's costumed one if it exists and costumes are
    /// on, else `base`.
    static func asset(_ base: String, on date: Date = Date(), calendar: Calendar = .current,
                      defaults: UserDefaults = .standard) -> String {
        guard defaults.object(forKey: SettingsKey.seasonalCostumes) as? Bool ?? true,
              let costume = costume(on: date, calendar: calendar, defaults: defaults) else { return base }
        let name = costume.asset(base)
        return exists(name) ? name : base
    }

    static func costume(on date: Date, calendar: Calendar, defaults: UserDefaults = .standard) -> GazzaCostume? {
        if let forced = defaults.string(forKey: overrideKey) {
            return GazzaCostume(rawValue: forced)
        }
        return GazzaCostume.on(date, calendar: calendar)
    }

    /// Whether any costume has a picture yet: until then Settings doesn't offer them.
    static var hasAnyCostume: Bool {
        if let known = anyCostume { return known }
        let found = GazzaCostume.allCases.contains { costume in knownPictures.contains { exists(costume.asset($0)) } }
        anyCostume = found
        return found
    }

    /// The pictures of Gazza the app draws, for `hasAnyCostume`.
    static let knownPictures = [
        "GazzaConfident", "GazzaExcited", "GazzaSceptical", "GazzaProud", "GazzaDramatic", "GazzaSatisfied",
        "GazzaOverwhelmed", "GazzaRevealConfident", "GazzaRevealEncore", "GazzaRevealOverwhelmed",
        "GazzaCleared", "GazzaEmptyTrousers", "GazzaBouquet", "GazzaConductor", "GazzaLounging", "GazzaRescue",
        "GazzaTodayConfident", "GazzaWelcomeBow", "GazzaWelcomeDo", "GazzaWelcomePlan", "GazzaUpdate",
    ]

    private static var known: [String: Bool] = [:]
    private static var anyCostume: Bool?

    private static func exists(_ name: String) -> Bool {
        if let found = known[name] { return found }
        #if canImport(UIKit)
        let found = UIImage(named: name) != nil
        #elseif canImport(AppKit)
        let found = NSImage(named: name) != nil
        #else
        let found = false
        #endif
        known[name] = found
        return found
    }
}
