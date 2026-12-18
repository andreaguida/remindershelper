import AppKit
import SwiftUI
import EventKit

// MARK: - Stato del pannello

@MainActor
final class EntryModel: ObservableObject {
    @Published var title = "" { didSet { if title != oldValue { detectDate() } } }
    @Published var notes = ""
    @Published var due = Due() { didSet { if !settingFromTitle { dueFromTitle = false } } }
    /// Date phrase found in the title ("mercoledì prossimo alle 10")
    @Published private(set) var detected: DateMatch?
    private var dueFromTitle = false
    private var settingFromTitle = false
    private var ignoredPhrase: String?
    /// Autofilled titles (web pages, emails) aren't scanned until the user edits them
    private var autofilledTitle: String?
    @Published var priority = 0          // EventKit: 0 nessuna, 9 bassa, 5 media, 1 alta
    @Published var listID: String?
    @Published var link: AutofillContext?
    @Published var autofillLoading = false
    @Published var errorMessage: String?

    /// Solo per gli screenshot: lista finta, per non mostrare le liste reali.
    var demoList: (title: String, color: NSColor)?

    func apply(_ ctx: AutofillContext?) {
        autofillLoading = false
        guard let ctx else { return }
        if title.trimmingCharacters(in: .whitespaces).isEmpty {
            autofilledTitle = ctx.title
            title = ctx.title
        }
        if ctx.url != nil { link = ctx }
    }

    // MARK: Dates in the title

    private func setDue(_ d: Due) {
        settingFromTitle = true
        due = d
        settingFromTitle = false
    }

    private func detectDate() {
        var match: DateMatch?
        if AppSettings.shared.parseDatesInTitle, title != autofilledTitle {
            match = NaturalDate.find(in: title, monthFirst: WhenParser.monthFirst)
            if let m = match, m.phrase.lowercased() == ignoredPhrase { match = nil }
        }
        detected = match
        if let match {
            if !due.isSet || dueFromTitle {
                setDue(Due(match.result))
                dueFromTitle = true
            }
        } else if dueFromTitle {
            setDue(Due())
            dueFromTitle = false
        }
    }

    /// Keeps the words in the title and drops the date taken from them.
    func ignoreDetectedDate() {
        ignoredPhrase = detected?.phrase.lowercased()
        if dueFromTitle { setDue(Due()); dueFromTitle = false }
        detected = nil
    }

    /// The title to save: without the recognised date phrase.
    var titleToSave: String {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let detected, let m = NaturalDate.find(in: t, monthFirst: WhenParser.monthFirst),
              m.phrase.lowercased() == detected.phrase.lowercased() else { return t }
        let cleaned = NaturalDate.remove(m, from: t)
        return cleaned.isEmpty ? t : cleaned
    }
}

enum Priority {
    static let values = [0, 9, 5, 1]
    static func label(_ v: Int) -> String {
        switch v {
        case 9: return L("Bassa", "Low")
        case 5: return L("Media", "Medium")
        case 1: return L("Alta", "High")
        default: return L("Nessuna", "None")
        }
    }
    static func marks(_ v: Int) -> String {
        switch v { case 9: return "!"; case 5: return "!!"; case 1: return "!!!"; default: return "" }
    }
    static func color(_ v: Int) -> Color {
        switch v { case 1: return .red; case 5: return .orange; case 9: return .blue; default: return .secondary }
    }
}

// MARK: - Accesso ai promemoria (EventKit)

@MainActor
final class ReminderStore: ObservableObject {
    let ek = EKEventStore()
    @Published private(set) var lists: [EKCalendar] = []
    @Published private(set) var status: EKAuthorizationStatus = EKEventStore.authorizationStatus(for: .reminder)

    private static let lastListKey = "lastListID"
    private static let lastListDateKey = "lastListDate"
    /// Dopo quanto l'ultima lista usata smette di essere proposta.
    static let lastListLifetime: TimeInterval = 15 * 60

    init() {
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: ek, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.reload() }
        }
        reload()
    }

    var hasAccess: Bool { status == .fullAccess }

    func requestAccess() async {
        if EKEventStore.authorizationStatus(for: .reminder) == .notDetermined {
            _ = try? await ek.requestFullAccessToReminders()
        }
        status = EKEventStore.authorizationStatus(for: .reminder)
        reload()
    }

    func reload() {
        status = EKEventStore.authorizationStatus(for: .reminder)
        guard hasAccess else { lists = []; return }
        ek.refreshSourcesIfNecessary()
        lists = ek.calendars(for: .reminder)
            .filter { $0.allowsContentModifications }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    func list(id: String?) -> EKCalendar? {
        guard let id, hasAccess else { return nil }
        return ek.calendar(withIdentifier: id)
    }

    var defaultList: EKCalendar? { hasAccess ? ek.defaultCalendarForNewReminders() : nil }

    func preferredListID() -> String? {
        let choice = AppSettings.shared.defaultListChoice
        let d = UserDefaults.standard
        if choice == AppSettings.lastUsedList {
            if let last = d.string(forKey: Self.lastListKey), list(id: last) != nil,
               let when = d.object(forKey: Self.lastListDateKey) as? Date,
               Date().timeIntervalSince(when) < Self.lastListLifetime {
                return last
            }
        } else if !choice.isEmpty, list(id: choice) != nil {
            return choice
        }
        return defaultList?.calendarIdentifier
    }

    func add(title: String, notes: String, url: URL?, due: Due, priority: Int, listID: String?) throws {
        guard hasAccess else {
            throw NSError(domain: "RemindersHelper", code: 1, userInfo: [NSLocalizedDescriptionKey:
                L("Reminders Helper non ha accesso ai promemoria.", "Reminders Helper can't access your reminders.")])
        }
        guard let cal = list(id: listID) ?? defaultList else {
            throw NSError(domain: "RemindersHelper", code: 2, userInfo: [NSLocalizedDescriptionKey:
                L("Nessuna lista disponibile.", "No list available.")])
        }
        let r = EKReminder(eventStore: ek)
        r.title = title
        r.notes = notes.isEmpty ? nil : notes
        r.priority = priority
        r.calendar = cal
        if due.recurrence != nil && due.date == nil {
            r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        }
        if let rule = due.recurrence {
            let days = rule.weekdays.compactMap { EKWeekday(rawValue: $0) }.map { EKRecurrenceDayOfWeek($0) }
            let freq: EKRecurrenceFrequency
            switch rule.frequency {
            case .daily: freq = .daily
            case .weekly: freq = .weekly
            case .monthly: freq = .monthly
            case .yearly: freq = .yearly
            }
            r.addRecurrenceRule(EKRecurrenceRule(recurrenceWith: freq, interval: max(1, rule.interval),
                                                 daysOfTheWeek: days.isEmpty ? nil : days, daysOfTheMonth: nil,
                                                 monthsOfTheYear: nil, weeksOfTheYear: nil, daysOfTheYear: nil,
                                                 setPositions: nil, end: nil))
        }
        if let date = due.date {
            let c = Calendar.current
            if due.hasTime {
                var comps = c.dateComponents([.year, .month, .day, .hour, .minute], from: date)
                comps.timeZone = TimeZone.current
                r.dueDateComponents = comps
                r.addAlarm(EKAlarm(absoluteDate: date))
            } else {
                r.dueDateComponents = c.dateComponents([.year, .month, .day], from: date)
            }
        }
        try ek.save(r, commit: true)
        UserDefaults.standard.set(cal.calendarIdentifier, forKey: Self.lastListKey)
        UserDefaults.standard.set(Date(), forKey: Self.lastListDateKey)

        // Il link va nel campo URL del promemoria. Se non riesce, finisce nelle note.
        if let url, !RHSetReminderURL(r.calendarItemIdentifier, url) {
            let s = url.absoluteString
            r.notes = notes.isEmpty ? s : notes + "\n\n" + s
            try? ek.save(r, commit: true)
        }
    }
}

/// Pallino colorato per le liste (non template, così mantiene il colore)
func colorDot(_ color: NSColor, size: CGFloat = 10) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
        color.setFill()
        NSBezierPath(ovalIn: rect.insetBy(dx: 0.5, dy: 0.5)).fill()
        return true
    }
    img.isTemplate = false
    return img
}
