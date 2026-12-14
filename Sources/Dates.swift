import Foundation
import SwiftUI

// MARK: - Data/ora del promemoria

struct Due: Equatable {
    var date: Date? = nil
    var hasTime = false
    var recurrence: Recurrence? = nil

    init(date: Date? = nil, hasTime: Bool = false, recurrence: Recurrence? = nil) {
        self.date = date; self.hasTime = hasTime; self.recurrence = recurrence
    }
    init(_ p: ParsedDate) { self.init(date: p.date, hasTime: p.hasTime, recurrence: p.recurrence) }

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
        return recurrence == nil ? base : base + " ↻"
    }

    var longLabel: String {
        guard let date else { return L("Nessuna data", "No date") }
        var s = Due.fmt("EEEE d MMMM y").string(from: date).capitalized(with: L10n.locale)
        if hasTime { s += L(", ore ", ", ") + Due.timeString(date) }
        if let recurrence { s += " · " + recurrence.label }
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

// MARK: - Date scritte a parole (vedi NaturalDate.swift)

enum WhenParser {
    static func next(weekday target: Int, from now: Date) -> Date {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        var off = (target - cal.component(.weekday, from: today) + 7) % 7
        if off == 0 { off = 7 }
        return cal.date(byAdding: .day, value: off, to: today)!
    }

    /// true when the locale writes the month before the day (12/15)
    static var monthFirst: Bool {
        (DateFormatter.dateFormat(fromTemplate: "dM", options: 0, locale: L10n.locale) ?? "d").hasPrefix("M")
    }

    static func parse(_ input: String, now: Date = Date()) -> Due? {
        NaturalDate.parse(input, now: now, monthFirst: monthFirst).map(Due.init)
    }
}

extension Recurrence {
    var label: String {
        let n = interval
        switch frequency {
        case .daily:
            return n == 1 ? L("Ogni giorno", "Every day") : L("Ogni \(n) giorni", "Every \(n) days")
        case .weekly:
            if weekdays == [2, 3, 4, 5, 6] { return L("Nei giorni feriali", "Every weekday") }
            if !weekdays.isEmpty {
                let f = DateFormatter(); f.locale = L10n.locale
                let names = weekdays.map { f.weekdaySymbols[$0 - 1] }
                let list = names.count > 1
                    ? names.dropLast().joined(separator: ", ") + L(" e ", " and ") + names.last!
                    : names[0]
                return (n == 1 ? L("Ogni ", "Every ") : L("Ogni \(n) settimane, ", "Every \(n) weeks, ")) + list
            }
            return n == 1 ? L("Ogni settimana", "Every week") : L("Ogni \(n) settimane", "Every \(n) weeks")
        case .monthly:
            return n == 1 ? L("Ogni mese", "Every month") : L("Ogni \(n) mesi", "Every \(n) months")
        case .yearly:
            return n == 1 ? L("Ogni anno", "Every year") : L("Ogni \(n) anni", "Every \(n) years")
        }
    }
}
