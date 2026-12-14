import Foundation

// Natural language dates in Italian and English, for Reminders Helper.
// NaturalDate.parse reads a whole string ("venerdì alle 9", "every 2 weeks").
// NaturalDate.find looks for a date phrase inside a reminder title
// ("Appuntamento dal medico mercoledì prossimo alle 10") and returns its range,
// so the app can set the date and remove the phrase from the title.

struct Recurrence: Equatable {
    enum Frequency: Equatable { case daily, weekly, monthly, yearly }
    var frequency: Frequency
    var interval: Int = 1
    var weekdays: [Int] = []   // Calendar weekdays, 1 = Sunday … 7 = Saturday
}

struct ParsedDate: Equatable {
    var date: Date
    var hasTime: Bool
    var recurrence: Recurrence?
}

struct DateMatch: Equatable {
    var range: Range<String.Index>
    var phrase: String
    var result: ParsedDate
}

enum NaturalDate {

    // MARK: Public API

    /// The whole string must be a date expression. `strict: false` also accepts abbreviations (lun, fri…).
    static func parse(_ text: String, now: Date = Date(), monthFirst: Bool = false, strict: Bool = false) -> ParsedDate? {
        let words = tokenize(text).map(\.word)
        guard !words.isEmpty else { return nil }
        return Parser(words, now: now, monthFirst: monthFirst, strict: strict).run()
    }

    /// The first (and longest) date phrase inside `text`.
    static func find(in text: String, now: Date = Date(), monthFirst: Bool = false) -> DateMatch? {
        let toks = tokenize(text)
        let words = toks.map(\.word)
        for i in 0..<words.count {
            let maxJ = min(words.count, i + 12)
            var j = maxJ
            while j > i {
                if !fillers.contains(words[j - 1]),
                   let r = Parser(Array(words[i..<j]), now: now, monthFirst: monthFirst, strict: true).run() {
                    let range = toks[i].range.lowerBound..<toks[j - 1].range.upperBound
                    return DateMatch(range: range, phrase: String(text[range]), result: r)
                }
                j -= 1
            }
        }
        return nil
    }

    /// `text` without the matched phrase, tidied up.
    static func remove(_ match: DateMatch, from text: String) -> String {
        guard match.range.upperBound <= text.endIndex else { return text }
        var t = text
        t.removeSubrange(match.range)
        while t.contains("  ") { t = t.replacingOccurrences(of: "  ", with: " ") }
        t = t.replacingOccurrences(of: " ,", with: ",")
        let junk = CharacterSet.whitespaces.union(CharacterSet(charactersIn: ",;:-–—"))
        return t.trimmingCharacters(in: junk)
    }

    // MARK: Tokens

    struct Token { let word: String; let range: Range<String.Index> }

    private static let elisions: Set<String> = ["l'", "dell'", "all'", "dall'", "nell'", "sull'", "un'", "quest'", "d'", "mezz'"]

    static func tokenize(_ s: String) -> [Token] {
        var out: [Token] = []
        let trimChars = CharacterSet(charactersIn: ",.;:!?()[]{}\"«»“”")
        var i = s.startIndex
        while i < s.endIndex {
            while i < s.endIndex, s[i].isWhitespace { i = s.index(after: i) }
            guard i < s.endIndex else { break }
            var j = i
            while j < s.endIndex, !s[j].isWhitespace { j = s.index(after: j) }
            // Trim punctuation around the word (but not inside, like 9.30 or 15/12)
            var a = i, b = j
            while a < b, s[a].unicodeScalars.allSatisfy({ trimChars.contains($0) }) { a = s.index(after: a) }
            while b > a, s[s.index(before: b)].unicodeScalars.allSatisfy({ trimChars.contains($0) }) { b = s.index(before: b) }
            if a < b {
                let raw = String(s[a..<b]).replacingOccurrences(of: "’", with: "'")
                let norm = raw.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "it_IT"))
                if let q = norm.firstIndex(of: "'"), norm.index(after: q) < norm.endIndex,
                   elisions.contains(String(norm[...q])), norm.count == raw.count {
                    let n = norm.distance(from: norm.startIndex, to: q) + 1
                    let mid = s.index(a, offsetBy: n)
                    let prefix = String(norm[...q])
                    let rest = String(norm[norm.index(after: q)...])
                    out.append(Token(word: prefix == "mezz'" ? "mezz" : prefix, range: a..<mid))
                    out.append(Token(word: rest, range: mid..<b))
                } else {
                    out.append(Token(word: norm.replacingOccurrences(of: "'", with: ""), range: a..<b))
                }
            }
            i = j
        }
        return out
    }

    // MARK: Vocabulary

    static let fillers: Set<String> = [
        "il", "lo", "la", "i", "gli", "le", "l'", "di", "del", "della", "dello", "dell'", "dei", "delle", "d'",
        "al", "alla", "a", "ad", "per", "entro", "fino", "on", "the", "of", "by", "for", "until", "till", "at", "in",
    ]
    static let nextMods: Set<String> = ["prossimo", "prossima", "next", "coming", "seguente", "successivo", "successiva"]
    static let thisMods: Set<String> = ["questo", "questa", "this", "quest'"]

    static let weekdays: [String: Int] = [
        "domenica": 1, "lunedi": 2, "martedi": 3, "mercoledi": 4, "giovedi": 5, "venerdi": 6, "sabato": 7,
        "domeniche": 1, "sabati": 7,
        "sunday": 1, "monday": 2, "tuesday": 3, "wednesday": 4, "thursday": 5, "friday": 6, "saturday": 7,
        "sundays": 1, "mondays": 2, "tuesdays": 3, "wednesdays": 4, "thursdays": 5, "fridays": 6, "saturdays": 7,
    ]
    static let weekdayAbbr: [String: Int] = [
        "dom": 1, "lun": 2, "mar": 3, "mer": 4, "gio": 5, "ven": 6, "sab": 7,
        "sun": 1, "mon": 2, "tue": 3, "tues": 3, "wed": 4, "thu": 5, "thur": 5, "thurs": 5, "fri": 6, "sat": 7,
    ]
    static let months: [String: Int] = [
        "gennaio": 1, "febbraio": 2, "marzo": 3, "aprile": 4, "maggio": 5, "giugno": 6,
        "luglio": 7, "agosto": 8, "settembre": 9, "ottobre": 10, "novembre": 11, "dicembre": 12,
        "january": 1, "february": 2, "march": 3, "april": 4, "may": 5, "june": 6,
        "july": 7, "august": 8, "september": 9, "october": 10, "november": 11, "december": 12,
    ]
    static let monthAbbr: [String: Int] = [
        "gen": 1, "feb": 2, "mar": 3, "apr": 4, "mag": 5, "giu": 6, "lug": 7, "ago": 8, "set": 9, "sett": 9,
        "ott": 10, "nov": 11, "dic": 12, "jan": 1, "jun": 6, "jul": 7, "aug": 8, "sep": 9, "sept": 9,
        "oct": 10, "dec": 12,
    ]
    static let numbers: [String: Int] = [
        "un": 1, "uno": 1, "una": 1, "un'": 1, "due": 2, "tre": 3, "quattro": 4, "cinque": 5, "sei": 6,
        "sette": 7, "otto": 8, "nove": 9, "dieci": 10, "undici": 11, "dodici": 12, "quindici": 15,
        "venti": 20, "trenta": 30,
        "a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7,
        "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "fifteen": 15, "twenty": 20, "thirty": 30,
    ]
    static let ordinals: [String: Int] = [
        "primo": 1, "prima": 1, "secondo": 2, "seconda": 2, "terzo": 3, "terza": 3, "quarto": 4, "quarta": 4,
        "quinto": 5, "quinta": 5, "ultimo": -1, "ultima": -1, "penultimo": -2, "penultima": -2,
        "first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5, "last": -1,
    ]
    static let beforeWords: Set<String> = ["prima", "before"]
    static let afterWords: Set<String> = ["dopo", "after"]

    /// Prepositions that turn a bare holiday name into a date ("a Natale", "per Pasqua", "on Christmas").
    static let holidayPreps: Set<String> = ["a", "ad", "per", "entro", "fino", "on", "for", "by", "until", "till", "at", "prima", "dopo", "before", "after"]

    // MARK: Holidays

    enum HolidayRule { case fixed(Int, Int), easter(Int), nthWeekday(month: Int, weekday: Int, n: Int) }

    static let holidays: [([String], HolidayRule)] = [
        (["vigilia", "di", "natale"], .fixed(12, 24)), (["christmas", "eve"], .fixed(12, 24)),
        (["natale"], .fixed(12, 25)), (["christmas", "day"], .fixed(12, 25)), (["christmas"], .fixed(12, 25)), (["xmas"], .fixed(12, 25)),
        (["santo", "stefano"], .fixed(12, 26)), (["boxing", "day"], .fixed(12, 26)),
        (["san", "silvestro"], .fixed(12, 31)), (["new", "years", "eve"], .fixed(12, 31)),
        (["capodanno"], .fixed(1, 1)), (["new", "years", "day"], .fixed(1, 1)), (["new", "years"], .fixed(1, 1)),
        (["epifania"], .fixed(1, 6)), (["befana"], .fixed(1, 6)),
        (["san", "valentino"], .fixed(2, 14)), (["valentines", "day"], .fixed(2, 14)), (["valentines"], .fixed(2, 14)),
        (["festa", "della", "donna"], .fixed(3, 8)), (["festa", "del", "papa"], .fixed(3, 19)),
        (["pasqua"], .easter(0)), (["easter", "sunday"], .easter(0)), (["easter"], .easter(0)),
        (["pasquetta"], .easter(1)), (["easter", "monday"], .easter(1)),
        (["festa", "della", "liberazione"], .fixed(4, 25)),
        (["festa", "dei", "lavoratori"], .fixed(5, 1)), (["primo", "maggio"], .fixed(5, 1)), (["may", "day"], .fixed(5, 1)),
        (["festa", "della", "mamma"], .nthWeekday(month: 5, weekday: 1, n: 2)), (["mothers", "day"], .nthWeekday(month: 5, weekday: 1, n: 2)),
        (["festa", "della", "repubblica"], .fixed(6, 2)),
        (["independence", "day"], .fixed(7, 4)), (["fourth", "of", "july"], .fixed(7, 4)),
        (["ferragosto"], .fixed(8, 15)),
        (["halloween"], .fixed(10, 31)),
        (["ognissanti"], .fixed(11, 1)), (["tutti", "i", "santi"], .fixed(11, 1)), (["all", "saints", "day"], .fixed(11, 1)),
        (["thanksgiving"], .nthWeekday(month: 11, weekday: 5, n: 4)),
        (["immacolata"], .fixed(12, 8)),
    ]

    static func easterSunday(_ y: Int) -> DateComponents {
        let a = y % 19, b = y / 100, c = y % 100, d = b / 4, e = b % 4
        let f = (b + 8) / 25, g = (b - f + 1) / 3, h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31, day = (h + l - 7 * m + 114) % 31 + 1
        return DateComponents(year: y, month: month, day: day)
    }

    static func date(of rule: HolidayRule, year: Int, calendar cal: Calendar) -> Date? {
        switch rule {
        case .fixed(let m, let d):
            return cal.date(from: DateComponents(year: year, month: m, day: d))
        case .easter(let offset):
            guard let e = cal.date(from: easterSunday(year)) else { return nil }
            return cal.date(byAdding: .day, value: offset, to: e)
        case .nthWeekday(let m, let wd, let n):
            return nthWeekday(n, wd, month: m, year: year, calendar: cal)
        }
    }

    static func nthWeekday(_ n: Int, _ weekday: Int, month: Int, year: Int, calendar cal: Calendar) -> Date? {
        guard let first = cal.date(from: DateComponents(year: year, month: month, day: 1)) else { return nil }
        if n > 0 {
            let off = (weekday - cal.component(.weekday, from: first) + 7) % 7
            let d = cal.date(byAdding: .day, value: off + 7 * (n - 1), to: first)!
            return cal.component(.month, from: d) == month ? d : nil
        }
        let next = cal.date(byAdding: .month, value: 1, to: first)!
        let last = cal.date(byAdding: .day, value: -1, to: next)!
        let off = (cal.component(.weekday, from: last) - weekday + 7) % 7
        return cal.date(byAdding: .day, value: -off + 7 * (n + 1), to: last)
    }

    // MARK: Parser

    private enum Part { case morning, afternoon, evening, night }

    private final class Parser {
        let t: [String]
        let now: Date
        let cal = Calendar.current
        let today: Date
        let monthFirst: Bool
        let strict: Bool
        var p = 0
        var day: Date?
        var hh = -1, mm = 0
        var meridiem = false
        var part: Part?
        var rec: Recurrence?
        var absolute: Date?
        var anchor = false

        init(_ t: [String], now: Date, monthFirst: Bool, strict: Bool) {
            self.t = t; self.now = now; self.monthFirst = monthFirst; self.strict = strict
            today = cal.startOfDay(for: now)
        }

        func w(_ k: Int = 0) -> String? { p + k >= 0 && p + k < t.count ? t[p + k] : nil }
        func plus(_ n: Int, _ c: Calendar.Component = .day, from d: Date? = nil) -> Date {
            cal.date(byAdding: c, value: n, to: d ?? today)!
        }
        func weekday(_ s: String?) -> Int? {
            guard let s else { return nil }
            return NaturalDate.weekdays[s] ?? (strict ? nil : NaturalDate.weekdayAbbr[s])
        }
        func month(_ s: String?) -> Int? {
            guard let s else { return nil }
            return NaturalDate.months[s] ?? (strict ? nil : NaturalDate.monthAbbr[s])
        }
        func number(_ s: String?) -> Int? {
            guard let s else { return nil }
            return Int(s) ?? NaturalDate.numbers[s]
        }
        /// "15", "15th", "1st", "2nd", "3rd", "1°"
        func dayNumber(_ s: String?) -> Int? {
            guard var s else { return nil }
            for suf in ["st", "nd", "rd", "th", "°", "o"] where s.hasSuffix(suf) && s.count > suf.count {
                s.removeLast(suf.count); break
            }
            guard let n = Int(s), (1...31).contains(n) else { return nil }
            return n
        }
        /// Next occurrence of a weekday; `includeToday` for "this friday".
        func next(_ wd: Int, includeToday: Bool = false, from base: Date? = nil) -> Date {
            let b = base ?? today
            var off = (wd - cal.component(.weekday, from: b) + 7) % 7
            if off == 0 && !includeToday { off = 7 }
            return plus(off, from: b)
        }
        func nextOccurrence(month m: Int, day d: Int) -> Date? {
            let y = cal.component(.year, from: today)
            guard let date = cal.date(from: DateComponents(year: y, month: m, day: d)) else { return nil }
            return date < today ? cal.date(from: DateComponents(year: y + 1, month: m, day: d)) : date
        }
        func skipFillers() { while let x = w(), NaturalDate.fillers.contains(x) { p += 1 } }

        // MARK: Run

        func run() -> ParsedDate? {
            while p < t.count {
                if step() { continue }
                return nil
            }
            return finish()
        }

        func step() -> Bool {
            let start = p
            for recognizer in [holidayRelative, relativeDay, every, inN, ordinalWeekday, weekdayPhrase,
                               weekWords, endOf, holiday, numericDate, dayMonthName, monthNameDay,
                               dayOfMonth, timePhrase, plainTime, partOfDay] {
                if recognizer() { return true }
                p = start
            }
            if let x = w(), NaturalDate.fillers.contains(x) { p += 1; return true }
            return false
        }

        // MARK: Recognizers

        func relativeDay() -> Bool {
            guard let x = w() else { return false }
            switch x {
            case "oggi", "today": day = today
            case "stasera", "tonight": day = today; part = .evening
            case "stamattina", "stamani": day = today; part = .morning
            case "stanotte": day = today; part = .night
            case "domani", "tomorrow", "tmr", "tmrw": day = plus(1)
            case "domattina": day = plus(1); part = .morning
            case "dopodomani": day = plus(2)
            case "day":
                guard w(1) == "after", w(2) == "tomorrow" else { return false }
                day = plus(2); p += 2
            default: return false
            }
            p += 1; anchor = true
            return true
        }

        func partOfDay() -> Bool {
            switch w() {
            case "mattina", "mattino", "morning": part = .morning
            case "pomeriggio", "afternoon": part = .afternoon
            case "sera", "serata", "evening": part = .evening
            case "notte", "night": part = .night
            default: return false
            }
            p += 1
            return true
        }

        func weekWords() -> Bool {
            guard let x = w() else { return false }
            let prevNext = p > 0 && NaturalDate.nextMods.contains(t[p - 1])
            let followNext = w(1).map { NaturalDate.nextMods.contains($0) } ?? false
            switch x {
            case "weekend":
                let sat = next(7, includeToday: true)
                let isWeekend = [1, 7].contains(cal.component(.weekday, from: today))
                if prevNext || followNext { day = isWeekend ? next(7) : plus(7, from: sat) }
                else { day = isWeekend ? today : sat }
            case "settimana", "week":
                guard prevNext || followNext else { return false }
                day = next(2)
            case "mese", "month":
                guard prevNext || followNext else { return false }
                let start = cal.date(from: cal.dateComponents([.year, .month], from: today))!
                day = plus(1, .month, from: start)
            case "anno", "year":
                guard prevNext || followNext else { return false }
                day = cal.date(from: DateComponents(year: cal.component(.year, from: today) + 1, month: 1, day: 1))
            default:
                // a lone modifier is consumed by the next unit ("prossima settimana")
                if NaturalDate.nextMods.contains(x) || NaturalDate.thisMods.contains(x),
                   let n = w(1), ["settimana", "week", "mese", "month", "anno", "year", "weekend"].contains(n) {
                    p += 1
                    return true
                }
                return false
            }
            p += 1
            if followNext { p += 1 }
            anchor = true
            return true
        }

        func endOf() -> Bool {
            guard let x = w(), x == "fine" || x == "end" else { return false }
            p += 1
            skipFillers()
            let start = cal.date(from: cal.dateComponents([.year, .month], from: today))!
            switch w() {
            case "settimana": day = next(7, includeToday: true)
            case "week": day = next(6, includeToday: true)
            case "mese", "month": day = plus(-1, from: plus(1, .month, from: start))
            case "anno", "year": day = cal.date(from: DateComponents(year: cal.component(.year, from: today), month: 12, day: 31))
            default: return false
            }
            p += 1; anchor = true
            return true
        }

        func inN() -> Bool {
            guard let x = w(), ["tra", "fra", "in", "entro"].contains(x) else { return false }
            p += 1
            if w() == "mezz" || w() == "mezzora" {
                if w() == "mezz" { p += 1 }
                guard w() == "ora" || w(-1) == "mezzora" else { return false }
                if w() == "ora" { p += 1 }
                absolute = now.addingTimeInterval(1800); anchor = true
                return true
            }
            if w() == "half", w(1) == "an", w(2) == "hour" {
                p += 3; absolute = now.addingTimeInterval(1800); anchor = true
                return true
            }
            guard let n = number(w()), n > 0, n < 1000 else { return false }
            p += 1
            guard let u = w() else { return false }
            p += 1
            if let wd = weekday(u) {
                day = plus(7 * (n - 1), from: next(wd)); anchor = true
                return true
            }
            switch u {
            case "giorno", "giorni", "day", "days": day = plus(n)
            case "settimana", "settimane", "week", "weeks": day = plus(7 * n)
            case "mese", "mesi", "month", "months": day = plus(n, .month)
            case "anno", "anni", "year", "years": day = plus(n, .year)
            case "ora", "ore", "hour", "hours", "h": absolute = now.addingTimeInterval(Double(n) * 3600)
            case "minuto", "minuti", "minute", "minutes", "min": absolute = now.addingTimeInterval(Double(n) * 60)
            default: return false
            }
            anchor = true
            return true
        }

        func every() -> Bool {
            guard let x = w() else { return false }
            switch x {
            case "quotidianamente", "daily": rec = Recurrence(frequency: .daily)
            case "settimanalmente", "weekly": rec = Recurrence(frequency: .weekly)
            case "mensilmente", "monthly": rec = Recurrence(frequency: .monthly)
            case "annualmente", "yearly", "annually": rec = Recurrence(frequency: .yearly)
            case "ogni", "every", "each", "tutti", "tutte":
                p += 1
                if x == "tutti" || x == "tutte" { guard w() == "i" || w() == "le" else { return false }; p += 1 }
                var interval = 1
                if w() == "altro" || w() == "altra" || w() == "other" { interval = 2; p += 1 }
                else if let n = number(w()), n > 1, let u = w(1), !NaturalDate.fillers.contains(u) { interval = n; p += 1 }
                guard let u = w() else { return false }
                if let wd = weekday(u) {
                    var days = [wd]
                    p += 1
                    while let c = w(), c == "e" || c == "and", let d = weekday(w(1)) { days.append(d); p += 2 }
                    rec = Recurrence(frequency: .weekly, interval: interval, weekdays: days)
                    anchor = true
                    return true
                }
                switch u {
                case "giorno", "giorni", "day", "days":
                    if w(1) == "feriale" || w(1) == "feriali" || w(1) == "lavorativo" || w(1) == "lavorativi" {
                        p += 1
                        rec = Recurrence(frequency: .weekly, weekdays: [2, 3, 4, 5, 6])
                    } else {
                        rec = Recurrence(frequency: .daily, interval: interval)
                    }
                case "weekday", "weekdays":
                    rec = Recurrence(frequency: .weekly, weekdays: [2, 3, 4, 5, 6])
                case "settimana", "settimane", "week", "weeks": rec = Recurrence(frequency: .weekly, interval: interval)
                case "mese", "mesi", "month", "months": rec = Recurrence(frequency: .monthly, interval: interval)
                case "anno", "anni", "year", "years": rec = Recurrence(frequency: .yearly, interval: interval)
                default: return false
                }
                return finishEvery()
            default: return false
            }
            p += 1; anchor = true
            return true
        }
        func finishEvery() -> Bool { p += 1; anchor = true; return true }

        /// "il primo lunedì di marzo", "l'ultimo venerdì del mese", "the second tuesday of next month"
        func ordinalWeekday() -> Bool {
            guard let n = NaturalDate.ordinals[w() ?? ""], let wd = weekday(w(1)) else { return false }
            p += 2
            skipFillers()
            var y = cal.component(.year, from: today)
            var m = cal.component(.month, from: today)
            var explicitMonth = false
            if let mo = month(w()) {
                m = mo; explicitMonth = true; p += 1
                if let yy = Int(w() ?? ""), yy > 1900 { y = yy; p += 1 }
            } else if let u = w(), u == "mese" || u == "month" {
                p += 1
                if let mod = w(), NaturalDate.nextMods.contains(mod) { p += 1; m += 1 }
            } else if let mod = w(), NaturalDate.nextMods.contains(mod), let u = w(1), u == "mese" || u == "month" {
                p += 2; m += 1
            }
            if m > 12 { m -= 12; y += 1 }
            guard var d = NaturalDate.nthWeekday(n, wd, month: m, year: y, calendar: cal) else { return false }
            if d < today {
                if explicitMonth { y += 1 } else { m += 1; if m > 12 { m = 1; y += 1 } }
                guard let d2 = NaturalDate.nthWeekday(n, wd, month: m, year: y, calendar: cal) else { return false }
                d = d2
            }
            day = d; anchor = true
            return true
        }

        /// "venerdì", "venerdì prossimo", "next friday", "this friday",
        /// "il giovedì prima di Natale", "the friday after Easter", "mercoledì della prossima settimana"
        func weekdayPhrase() -> Bool {
            var includeToday = false
            if let x = w(), NaturalDate.nextMods.contains(x) { p += 1 }
            else if let x = w(), NaturalDate.thisMods.contains(x) { p += 1; includeToday = true }
            guard let wd = weekday(w()) else { return false }
            p += 1
            if let x = w(), NaturalDate.nextMods.contains(x) { p += 1 }
            // relative to a holiday
            let save = p
            if let x = w(), NaturalDate.beforeWords.contains(x) || NaturalDate.afterWords.contains(x) {
                p += 1
                skipFillers()
                if let h = holidayDate() {
                    if NaturalDate.beforeWords.contains(x) {
                        var off = (cal.component(.weekday, from: h) - wd + 7) % 7
                        if off == 0 { off = 7 }
                        day = plus(-off, from: h)
                    } else {
                        day = next(wd, from: h)
                    }
                    if day! < today { return false }
                    anchor = true
                    return true
                }
                p = save
            }
            // "mercoledì della prossima settimana", "friday next week"
            let save2 = p
            skipFillers()
            if let a = w(), let b = w(1),
               (NaturalDate.nextMods.contains(a) && ["settimana", "week"].contains(b)) ||
               (["settimana", "week"].contains(a) && NaturalDate.nextMods.contains(b)) {
                p += 2
                let monday = next(2)
                day = plus((wd + 5) % 7, from: monday)
                anchor = true
                return true
            }
            p = save2
            day = next(wd, includeToday: includeToday); anchor = true
            return true
        }

        /// Matches a holiday name at p and returns its next date.
        func holidayDate() -> Date? {
            var best: ([String], HolidayRule)?
            for h in NaturalDate.holidays where p + h.0.count <= t.count && Array(t[p..<(p + h.0.count)]) == h.0 {
                if best == nil || h.0.count > best!.0.count { best = h }
            }
            guard let h = best else { return nil }
            p += h.0.count
            let y = cal.component(.year, from: today)
            if let d = NaturalDate.date(of: h.1, year: y, calendar: cal), d >= today { return d }
            return NaturalDate.date(of: h.1, year: y + 1, calendar: cal)
        }

        func holiday() -> Bool {
            if strict {
                // a bare holiday name in a title is usually a noun ("regali di Natale")
                guard p > 0, NaturalDate.holidayPreps.contains(t[p - 1]) else { return false }
            }
            guard let d = holidayDate() else { return false }
            day = d; anchor = true
            return true
        }

        /// "3 giorni prima di Natale", "2 weeks after Easter", "il giorno dopo Pasqua"
        func holidayRelative() -> Bool {
            var n = 1
            if let k = number(w()) { n = k; p += 1 }
            guard let u = w() else { return false }
            var mult = 0
            switch u {
            case "giorno", "giorni", "day", "days": mult = 1
            case "settimana", "settimane", "week", "weeks": mult = 7
            default: return false
            }
            p += 1
            guard let x = w(), NaturalDate.beforeWords.contains(x) || NaturalDate.afterWords.contains(x) else { return false }
            p += 1
            skipFillers()
            guard let h = holidayDate() else { return false }
            let d = plus(NaturalDate.beforeWords.contains(x) ? -n * mult : n * mult, from: h)
            guard d >= today else { return false }
            day = d; anchor = true
            return true
        }

        /// "15/12", "15/12/2026", "15-12-2026" (US order when the locale puts the month first)
        func numericDate() -> Bool {
            guard let x = w(), x.first?.isNumber == true else { return false }
            let slash = x.contains("/")
            let parts = x.split(whereSeparator: { $0 == "/" || $0 == "-" }).map(String.init)
            guard parts.count >= 2, parts.count <= 3, parts.allSatisfy({ Int($0) != nil }) else { return false }
            if !slash && parts.count < 3 { return false }   // "3-1" is more likely a score
            let a = Int(parts[0])!, b = Int(parts[1])!
            let (d, m) = monthFirst ? (b, a) : (a, b)
            guard (1...12).contains(m), (1...31).contains(d) else { return false }
            if parts.count == 3 {
                var y = Int(parts[2])!
                if y < 100 { y += 2000 }
                guard let date = cal.date(from: DateComponents(year: y, month: m, day: d)) else { return false }
                day = date
            } else {
                guard let date = nextOccurrence(month: m, day: d) else { return false }
                day = date
            }
            p += 1; anchor = true
            return true
        }

        /// "15 dicembre", "15 dicembre 2027", "the 15th of December"
        func dayMonthName() -> Bool {
            guard let d = dayNumber(w()) else { return false }
            p += 1
            if w() == "of" || w() == "di" { p += 1 }
            guard let m = month(w()) else { return false }
            p += 1
            if let y = Int(w() ?? ""), y > 1900 {
                p += 1
                guard let date = cal.date(from: DateComponents(year: y, month: m, day: d)) else { return false }
                day = date
            } else {
                guard let date = nextOccurrence(month: m, day: d) else { return false }
                day = date
            }
            anchor = true
            return true
        }

        /// "December 15", "dec 15th 2027"
        func monthNameDay() -> Bool {
            guard let m = month(w()), let d = dayNumber(w(1)) else { return false }
            p += 2
            if let y = Int(w() ?? ""), y > 1900 {
                p += 1
                guard let date = cal.date(from: DateComponents(year: y, month: m, day: d)) else { return false }
                day = date
            } else {
                guard let date = nextOccurrence(month: m, day: d) else { return false }
                day = date
            }
            anchor = true
            return true
        }

        /// "il 15", "the 15th": next time that day of the month comes round
        func dayOfMonth() -> Bool {
            guard p > 0, ["il", "the", "on", "l'"].contains(t[p - 1]), let d = dayNumber(w()) else { return false }
            p += 1
            var comps = cal.dateComponents([.year, .month], from: today)
            comps.day = d
            guard var date = cal.date(from: comps), cal.component(.day, from: date) == d else { return false }
            if date < today {
                comps.month! += 1
                guard let d2 = cal.date(from: comps) else { return false }
                date = d2
            }
            day = date; anchor = true
            return true
        }

        /// "alle 9", "alle 9:30", "alle 9 e mezza", "ore 21", "at 9pm", "at 9 pm", "all'una"
        func timePhrase() -> Bool {
            guard let x = w(), ["alle", "all'", "ore", "at", "@", "verso", "around", "dalle"].contains(x) else { return false }
            p += 1
            guard readTime(fromWords: true) else { return false }
            return true
        }

        /// "9:30", "21h", "9pm", "9.30", "18:00"
        func plainTime() -> Bool {
            guard let x = w(), x.first?.isNumber == true else { return false }
            let looksLikeTime = x.contains(":") || x.hasSuffix("am") || x.hasSuffix("pm") ||
                (x.hasSuffix("h") && Int(x.dropLast()) != nil) ||
                (x.contains(".") && x.split(separator: ".").count == 2 && x.split(separator: ".")[1].count == 2) ||
                (Int(x) != nil && ["am", "pm"].contains(w(1) ?? ""))
            guard looksLikeTime else { return false }
            return readTime(fromWords: false)
        }

        func readTime(fromWords: Bool) -> Bool {
            guard var x = w() else { return false }
            var mer: String?
            for s in ["am", "pm"] where x.hasSuffix(s) && x.count > 2 { x.removeLast(2); mer = s }
            if x.hasSuffix("h"), Int(x.dropLast()) != nil { x.removeLast() }
            x = x.replacingOccurrences(of: ".", with: ":")
            var h: Int, m = 0
            if x.contains(":") {
                let parts = x.split(separator: ":")
                guard parts.count == 2, let a = Int(parts[0]), let b = Int(parts[1]) else { return false }
                h = a; m = b
            } else if let a = Int(x) {
                h = a
            } else if fromWords, let a = NaturalDate.numbers[x], a <= 12 {
                h = a
            } else {
                return false
            }
            p += 1
            if mer == nil, let s = w(), s == "am" || s == "pm" { mer = s; p += 1 }
            // "e mezza", "e un quarto", "e tre quarti"
            if w() == "e" {
                if w(1) == "mezza" || w(1) == "mezzo" { m = 30; p += 2 }
                else if w(1) == "un" && w(2) == "quarto" { m = 15; p += 3 }
                else if w(1) == "tre" && w(2) == "quarti" { m = 45; p += 3 }
            }
            if let mer {
                guard (1...12).contains(h) else { return false }
                if mer == "pm" && h < 12 { h += 12 }
                if mer == "am" && h == 12 { h = 0 }
                meridiem = true
            }
            guard (0...23).contains(h), (0...59).contains(m) else { return false }
            hh = h; mm = m; anchor = true
            return true
        }

        // MARK: Finish

        func finish() -> ParsedDate? {
            guard anchor else { return nil }
            if let absolute { return ParsedDate(date: absolute, hasTime: true, recurrence: nil) }
            if hh >= 0 {
                if let part, !meridiem, hh < 12 {
                    switch part {
                    case .afternoon, .evening: hh += 12
                    case .night: if hh >= 6 { hh += 12 }
                    case .morning: break
                    }
                } else if part == nil, !meridiem, (1...6).contains(hh) {
                    hh += 12   // "alle 3" means 15:00
                }
            } else if let part, day != nil || rec != nil {
                switch part {
                case .morning: hh = 9
                case .afternoon: hh = 15
                case .evening: hh = 20
                case .night: hh = 22
                }
            }
            if day == nil, let rec {
                let weekdays = rec.weekdays
                day = weekdays.isEmpty ? today : weekdays.map { next($0, includeToday: true) }.min()
                if hh >= 0, day == today, let dt = cal.date(bySettingHour: hh, minute: mm, second: 0, of: today), dt <= now {
                    // today's slot has passed: first occurrence is the next one
                    if !weekdays.isEmpty { day = weekdays.map { next($0) }.min() }
                    else {
                        switch rec.frequency {
                        case .daily: day = plus(rec.interval)
                        case .weekly: day = plus(7 * rec.interval)
                        case .monthly: day = plus(rec.interval, .month)
                        case .yearly: day = plus(rec.interval, .year)
                        }
                    }
                }
            }
            if day == nil, hh >= 0 {
                day = today
                if let dt = cal.date(bySettingHour: hh, minute: mm, second: 0, of: today), dt <= now { day = plus(1) }
            }
            guard let d = day else { return nil }
            if hh >= 0, let dt = cal.date(bySettingHour: hh, minute: mm, second: 0, of: d) {
                return ParsedDate(date: dt, hasTime: true, recurrence: rec)
            }
            return ParsedDate(date: d, hasTime: false, recurrence: rec)
        }
    }
}
