import Foundation

// Tests for NaturalDate, with "now" fixed at Monday 14 December 2026, 09:49 (Europe/Rome).
var cal = Calendar.current
let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 9, minute: 49))!
let fd = DateFormatter(); fd.dateFormat = "yyyy-MM-dd"
let ft = DateFormatter(); ft.dateFormat = "yyyy-MM-dd HH:mm"

func show(_ r: ParsedDate?) -> String {
    guard let r else { return "nil" }
    var s = r.hasTime ? ft.string(from: r.date) : fd.string(from: r.date)
    if let rec = r.recurrence {
        s += " ↻\(rec.frequency)"
        if rec.interval > 1 { s += "/\(rec.interval)" }
        if !rec.weekdays.isEmpty { s += rec.weekdays.map { "[\($0)]" }.joined() }
    }
    return s
}

var fails = 0, total = 0
func check(_ input: String, _ expected: String) {
    total += 1
    let got = show(NaturalDate.parse(input, now: now))
    if got != expected { fails += 1; print("✗ parse  \"\(input)\"\n    expected \(expected)\n    got      \(got)") }
}
func title(_ input: String, _ expectedTitle: String?, _ expected: String = "") {
    total += 1
    let m = NaturalDate.find(in: input, now: now)
    let gotTitle = m.map { NaturalDate.remove($0, from: input) }
    let got = m.map { show($0.result) } ?? "nil"
    if gotTitle != expectedTitle || (expectedTitle != nil && got != expected) {
        fails += 1
        print("✗ title  \"\(input)\"\n    expected \(expectedTitle ?? "nil") | \(expected)\n    got      \(gotTitle ?? "nil") | \(got)  [phrase: \(m?.phrase ?? "-")]")
    }
}

// Whole-string parsing (the "When" field)
check("mercoledì prossimo", "2026-12-16")
check("mercoledi", "2026-12-16")
check("tra tre venerdì", "2027-01-01")
check("il giovedì prima di natale", "2026-12-24")
check("domani alle 9", "2026-12-15 09:00")
check("domani sera", "2026-12-15 20:00")
check("stasera alle 9", "2026-12-14 21:00")
check("venerdì alle 18:30", "2026-12-18 18:30")
check("tra 2 settimane", "2026-12-28")
check("tra 3 giorni", "2026-12-17")
check("in 3 days", "2026-12-17")
check("next friday", "2026-12-18")
check("the thursday before christmas", "2026-12-24")
check("il primo lunedì di marzo", "2027-03-01")
check("l'ultimo venerdì del mese", "2026-12-25")
check("last friday of the month", "2026-12-25")
check("pasqua", "2027-03-28")
check("il venerdì dopo pasqua", "2027-04-02")
check("3 giorni prima di natale", "2026-12-22")
check("ogni lunedì alle 9", "2026-12-21 09:00 ↻weekly[2]")
check("ogni giorno alle 8", "2026-12-15 08:00 ↻daily")
check("every 2 weeks", "2026-12-14 ↻weekly/2")
check("ogni lunedì e giovedì", "2026-12-14 ↻weekly[2][5]")
check("24 dicembre", "2026-12-24")
check("15/1", "2027-01-15")
check("dec 31 at 11pm", "2026-12-31 23:00")
check("fine mese", "2026-12-31")
check("prossima settimana", "2026-12-21")
check("la settimana prossima", "2026-12-21")
check("weekend", "2026-12-19")
check("alle 3", "2026-12-14 15:00")
check("mercoledì della prossima settimana", "2026-12-23")
check("tra mezz'ora", "2026-12-14 10:19")
check("ogni giorno feriale", "2026-12-14 ↻weekly[2][3][4][5][6]")
check("dopodomani", "2026-12-16")
check("day after tomorrow", "2026-12-16")
check("il 20", "2026-12-20")
check("a natale", "2026-12-25")
check("vigilia di natale", "2026-12-24")
check("festa della mamma", "2027-05-09")
check("first monday of next month", "2027-01-04")
check("tomorrow at 9:30am", "2026-12-15 09:30")
check("alle 9 e mezza", "2026-12-15 09:30")
check("alle 10 e mezza", "2026-12-14 10:30")
check("all'una", "2026-12-14 13:00")
check("venerdì alle 9 di sera", "2026-12-18 21:00")
check("tra un'ora", "2026-12-14 10:49")
check("in 2 hours", "2026-12-14 11:49")
check("ogni anno", "2026-12-14 ↻yearly")
check("every other day", "2026-12-14 ↻daily/2")
check("this friday", "2026-12-18")
check("tra 2 mesi", "2027-02-14")
check("il giorno dopo pasqua", "2027-03-29")
check("thanksgiving", "2027-11-25")

// Inside a title
title("Appuntamento dal medico mercoledì prossimo", "Appuntamento dal medico", "2026-12-16")
title("Appuntamento dal medico mercoledì prossimo alle 10", "Appuntamento dal medico", "2026-12-16 10:00")
title("Comprare regali di Natale", nil)
title("Regalo per la maestra il giovedì prima di Natale", "Regalo per la maestra", "2026-12-24")
title("Call John next Friday at 3pm", "Call John", "2026-12-18 15:00")
title("Pagare affitto ogni mese il 5", "Pagare affitto", "2027-01-05 ↻monthly")
title("Leggere 1984", nil)
title("Risultato 3-1", nil)
title("Cena a Natale con i nonni", "Cena con i nonni", "2026-12-25")
title("Portare la macchina dal meccanico tra tre venerdì", "Portare la macchina dal meccanico", "2027-01-01")
title("Riunione lunedì alle 15", "Riunione", "2026-12-21 15:00")
title("Palestra ogni martedì e giovedì alle 19", "Palestra", "2026-12-15 19:00 ↻weekly[3][5]")
title("Tra amici", nil)
title("Telefonare a Marco domani", "Telefonare a Marco", "2026-12-15")
title("Report for the board by Friday", "Report for the board", "2026-12-18")
title("Mar dei Caraibi", nil)
title("Tagliando auto il 20 gennaio", "Tagliando auto", "2027-01-20")
title("Dentist tomorrow 9:30am", "Dentist", "2026-12-15 09:30")
title("Rinnovare passaporto entro fine mese", "Rinnovare passaporto", "2026-12-31")
title("Pizza con gli amici sabato sera", "Pizza con gli amici", "2026-12-19 20:00")
title("Chiamare la nonna tra 2 ore", "Chiamare la nonna", "2026-12-14 11:49")
title("Prenotare vacanze in 3 weeks", "Prenotare vacanze", "2027-01-04")
title("Comprare il latte", nil)
title("Vedere 2 film", nil)
title("Ore di lavoro", nil)
title("Serata cinema", nil)

print("\n\(total - fails)/\(total) passed")
