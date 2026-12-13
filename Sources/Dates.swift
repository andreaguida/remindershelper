import Foundation
import SwiftUI

// MARK: - Data/ora del promemoria

struct Due: Equatable {
    var date: Date? = nil
    var hasTime = false

    var isSet: Bool { date != nil }

    private static func fmt(_ template: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = L10n.locale
        f.setLocalizedDateFormatFromTemplate(template)
        return f
    }

    static func timeString(_ d: Date) -> String { fmt("jm").string(from: d) }
    static func shortDay(_ d: Date) -> String { fmt("EEE d MMM").string(from: d) }

    private var isEvening: Bool {
        guard let date, hasTime else { return false }
        return Calendar.current.component(.hour, from: date) >= 18
    }

    var label: String {
        guard let date else { return L("Quando", "When") }
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: date)).day ?? 0
        var base: String
        switch days {
        case 0: base = isEvening ? L("Stasera", "Tonight") : L("Oggi", "Today")
        case 1: base = L("Domani", "Tomorrow")
        case 2..<7: base = Due.fmt("EEEE").string(from: date).capitalized(with: L10n.locale)
        default:
            let sameYear = cal.component(.year, from: date) == cal.component(.year, from: Date())
            base = Due.fmt(sameYear ? "d MMM" : "d MMM y").string(from: date)
        }
        if hasTime && !(days == 0 && isEvening && cal.component(.hour, from: date) == 20 && cal.component(.minute, from: date) == 0) {
            base += " · " + Due.timeString(date)
        }
        return base
    }

    var longLabel: String {
        guard let date else { return L("Nessuna data", "No date") }
        var s = Due.fmt("EEEE d MMMM y").string(from: date).capitalized(with: L10n.locale)
        if hasTime { s += L(", ore ", ", ") + Due.timeString(date) }
        return s
    }

    var symbol: String {
        guard let date else { return "calendar" }
        let cal = Calendar.current
        if cal.isDateInToday(date) { return isEvening ? "sunset.fill" : "sun.max.fill" }
        if cal.isDateInTomorrow(date) { return "arrow.forward.circle.fill" }
        return "calendar"
    }

    var tint: Color {
        guard let date else { return .secondary }
        let cal = Calendar.current
        if cal.isDateInToday(date) { return isEvening ? .pink : .orange }
        if cal.isDateInTomorrow(date) { return .teal }
        return .blue
    }

    // Scelte rapide
    static func today() -> Due { Due(date: Calendar.current.startOfDay(for: Date()), hasTime: false) }
    static func tonight() -> Due {
        Due(date: Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: Date()), hasTime: true)
    }
    static func tomorrow() -> Due {
        let cal = Calendar.current
        return Due(date: cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date())), hasTime: false)
    }
    static func weekend() -> Due { Due(date: WhenParser.next(weekday: 7, from: Date()), hasTime: false) }
    static func nextWeek() -> Due { Due(date: WhenParser.next(weekday: 2, from: Date()), hasTime: false) }
}

// MARK: - Date scritte a parole, in italiano e in inglese

enum WhenParser {
    private static let weekdays: [(String, Int)] = [
        ("domenica", 1), ("lunedi", 2), ("martedi", 3), ("mercoledi", 4), ("giovedi", 5), ("venerdi", 6), ("sabato", 7),
        ("sunday", 1), ("monday", 2), ("tuesday", 3), ("wednesday", 4), ("thursday", 5), ("friday", 6), ("saturday", 7),
        ("dom", 1), ("lun", 2), ("mar", 3), ("mer", 4), ("gio", 5), ("ven", 6), ("sab", 7),
        ("sun", 1), ("mon", 2), ("tue", 3), ("tues", 3), ("wed", 4), ("thu", 5), ("thur", 5), ("thurs", 5), ("fri", 6), ("sat", 7),
    ]
    private static let months: [(String, Int)] = [
        ("gennaio", 1), ("febbraio", 2), ("marzo", 3), ("aprile", 4), ("maggio", 5), ("giugno", 6),
        ("luglio", 7), ("agosto", 8), ("settembre", 9), ("ottobre", 10), ("novembre", 11), ("dicembre", 12),
        ("january", 1), ("february", 2), ("march", 3), ("april", 4), ("may", 5), ("june", 6),
        ("july", 7), ("august", 8), ("september", 9), ("october", 10), ("november", 11), ("december", 12),
        ("gen", 1), ("feb", 2), ("mar", 3), ("apr", 4), ("mag", 5), ("giu", 6),
        ("lug", 7), ("ago", 8), ("set", 9), ("ott", 10), ("nov", 11), ("dic", 12),
        ("jan", 1), ("jun", 6), ("jul", 7), ("aug", 8), ("sep", 9), ("sept", 9), ("oct", 10), ("dec", 12),
    ]
    private static let numberWords: [String: Int] = [
        "un": 1, "uno": 1, "una": 1, "due": 2, "tre": 3, "quattro": 4, "cinque": 5,
        "sei": 6, "sette": 7, "otto": 8, "nove": 9, "dieci": 10,
        "a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5,
        "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
    ]

    static func next(weekday target: Int, from now: Date) -> Date {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let cur = cal.component(.weekday, from: today)
        var off = (target - cur + 7) % 7
        if off == 0 { off = 7 }
        return cal.date(byAdding: .day, value: off, to: today)!
    }

    private static func number(_ s: String) -> Int? { Int(s) ?? numberWords[s] }

    /// "9", "9:30", "9.30", "21h", "9pm", "9:30am"
    private static func time(_ raw: String, meridiem: String? = nil) -> (Int, Int)? {
        var t = raw.replacingOccurrences(of: ".", with: ":")
        var mer = meridiem
        for suffix in ["am", "pm"] where t.hasSuffix(suffix) {
            t.removeLast(2); mer = suffix
        }
        if t.hasSuffix("h") { t.removeLast() }
        let parts = t.split(separator: ":").map(String.init)
        guard var h = parts.first.flatMap({ Int($0) }) else { return nil }
        let m = parts.count > 1 ? (Int(parts[1]) ?? -1) : 0
        if let mer {
            guard (1...12).contains(h) else { return nil }
            if mer == "pm" && h < 12 { h += 12 }
            if mer == "am" && h == 12 { h = 0 }
        }
        guard (0...23).contains(h), (0...59).contains(m) else { return nil }
        return (h, m)
    }

    private static func monthIndex(_ w: String) -> Int? { months.first { w == $0.0 }?.1 }

    private static func makeDate(_ y: Int, _ m: Int, _ d: Int) -> Date? {
        var c = DateComponents()
        c.year = y; c.month = m; c.day = d
        return Calendar.current.date(from: c)
    }

    /// true se nel formato locale il mese viene prima del giorno (es. Stati Uniti)
    private static var monthFirst: Bool {
        (DateFormatter.dateFormat(fromTemplate: "dM", options: 0, locale: L10n.locale) ?? "d").hasPrefix("M")
    }

    static func parse(_ input: String, now: Date = Date()) -> Due? {
        let q = input.lowercased()
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "it_IT"))
            .replacingOccurrences(of: ",", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return nil }
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let thisYear = cal.component(.year, from: now)
        var day: Date?
        var hh = -1, mm = 0
        var recognized = false
        let ws = q.split(separator: " ").map(String.init)
        var i = 0

        func setDay(_ d: Date?) { day = d; recognized = true }
        func setTime(_ t: (Int, Int)) { hh = t.0; mm = t.1; recognized = true }
        func plus(days n: Int) -> Date? { cal.date(byAdding: .day, value: n, to: today) }

        while i < ws.count {
            let w = ws[i]
            let nextW = i + 1 < ws.count ? ws[i + 1] : nil
            switch w {
            case "oggi", "today": setDay(today)
            case "stasera", "tonight": setDay(today); if hh < 0 { hh = 20 }
            case "stamattina", "stamani": setDay(today); if hh < 0 { hh = 9 }
            case "stanotte": setDay(today); if hh < 0 { hh = 23 }
            case "domani", "tomorrow", "tmr": setDay(plus(days: 1))
            case "dopodomani": setDay(plus(days: 2))
            case "mattina", "morning": if hh < 0 { hh = 9 }; recognized = true
            case "pomeriggio", "afternoon": if hh < 0 { hh = 15 }; recognized = true
            case "sera", "evening": if hh < 0 { hh = 20 }; recognized = true
            case "mezzogiorno", "noon", "midday": setTime((12, 0))
            case "weekend": setDay(next(weekday: 7, from: now))
            case "settimana", "week": setDay(next(weekday: 2, from: now))
            case "mese", "month":
                let start = cal.date(from: cal.dateComponents([.year, .month], from: today))!
                setDay(cal.date(byAdding: .month, value: 1, to: start))
            case "fine", "end":
                let target = nextW == "of" && i + 2 < ws.count ? ws[i + 2] : nextW
                if target == "settimana" || target == "week" {
                    setDay(next(weekday: 7, from: now))
                } else if target == "mese" || target == "month" {
                    let start = cal.date(from: cal.dateComponents([.year, .month], from: today))!
                    setDay(cal.date(byAdding: DateComponents(month: 1, day: -1), to: start))
                }
            case "day" where nextW == "after" && i + 2 < ws.count && ws[i + 2] == "tomorrow":
                setDay(plus(days: 2)); i += 2
            case "tra", "fra", "in":
                if let nw = nextW, let n = number(nw) {
                    let unit = i + 2 < ws.count ? ws[i + 2] : "giorni"
                    if unit.hasPrefix("or") || unit.hasPrefix("hour") || unit == "h" {
                        return Due(date: now.addingTimeInterval(Double(n) * 3600), hasTime: true)
                    } else if unit.hasPrefix("minut") || unit == "min" {
                        return Due(date: now.addingTimeInterval(Double(n) * 60), hasTime: true)
                    } else if unit.hasPrefix("settiman") || unit.hasPrefix("week") {
                        setDay(plus(days: 7 * n))
                    } else if unit.hasPrefix("mes") || unit.hasPrefix("month") {
                        setDay(cal.date(byAdding: .month, value: n, to: today))
                    } else {
                        setDay(plus(days: n))
                    }
                    i += (i + 2 < ws.count) ? 2 : 1
                } else if nextW == "mezz'ora" || nextW == "mezzora" {
                    return Due(date: now.addingTimeInterval(1800), hasTime: true)
                }
            case "alle", "ore", "h", "verso", "per", "all'", "a", "at", "by", "@":
                if let nw = nextW {
                    let mer = i + 2 < ws.count && ["am", "pm"].contains(ws[i + 2]) ? ws[i + 2] : nil
                    if let t = time(nw, meridiem: mer) {
                        setTime(t)
                        i += mer == nil ? 1 : 2
                    }
                }
            default:
                if let wd = weekdays.first(where: { w == $0.0 || (w.count > 4 && w.hasPrefix($0.0) && $0.0.count > 3) }) {
                    setDay(next(weekday: wd.1, from: now))
                } else if w.contains("/") || (w.contains("-") && w.first?.isNumber == true) {
                    let p = w.replacingOccurrences(of: "-", with: "/").split(separator: "/").compactMap { Int($0) }
                    if p.count >= 2 {
                        let (dd, mo) = monthFirst ? (p[1], p[0]) : (p[0], p[1])
                        if p.count >= 3 {
                            let y = p[2] < 100 ? p[2] + 2000 : p[2]
                            setDay(makeDate(y, mo, dd))
                        } else if let d = makeDate(thisYear, mo, dd) {
                            setDay(d < today ? makeDate(thisYear + 1, mo, dd) : d)
                        }
                    }
                } else if let n = Int(w.replacingOccurrences(of: "th", with: "").replacingOccurrences(of: "st", with: "")
                                        .replacingOccurrences(of: "nd", with: "").replacingOccurrences(of: "rd", with: "")),
                          let nw = nextW, let m = monthIndex(nw) {
                    // "15 dicembre", "15 dec"
                    var y = thisYear, consumed = 1
                    if i + 2 < ws.count, let yy = Int(ws[i + 2]), yy > 1900 { y = yy; consumed = 2 }
                    if let d = makeDate(y, m, n) { setDay(consumed == 1 && d < today ? makeDate(y + 1, m, n) : d) }
                    i += consumed
                } else if let m = monthIndex(w), let nw = nextW,
                          let n = Int(nw.replacingOccurrences(of: "th", with: "").replacingOccurrences(of: "st", with: "")
                                        .replacingOccurrences(of: "nd", with: "").replacingOccurrences(of: "rd", with: "")) {
                    // "dec 15", "december 15th"
                    if let d = makeDate(thisYear, m, n) { setDay(d < today ? makeDate(thisYear + 1, m, n) : d) }
                    i += 1
                } else if w.contains(":") || w.contains(".") || w.hasSuffix("am") || w.hasSuffix("pm")
                            || (w.hasSuffix("h") && Int(w.dropLast()) != nil) {
                    let mer = nextW.flatMap { ["am", "pm"].contains($0) ? $0 : nil }
                    if let t = time(w, meridiem: mer) { setTime(t); if mer != nil { i += 1 } }
                }
            }
            i += 1
        }

        guard recognized else { return nil }
        if day == nil, hh >= 0 {
            day = today
            if let d = cal.date(bySettingHour: hh, minute: mm, second: 0, of: today), d < now { day = plus(days: 1) }
        }
        guard let d = day else { return nil }
        if hh >= 0, let dt = cal.date(bySettingHour: hh, minute: mm, second: 0, of: d) {
            return Due(date: dt, hasTime: true)
        }
        return Due(date: d, hasTime: false)
    }
}
