import SwiftUI
import EventKit

struct MenuRow: View {
    let symbol: String
    let tint: Color
    let title: String
    var detail: String? = nil
    var checked = false
    var image: NSImage? = nil
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Group {
                    if let image {
                        Image(nsImage: image)
                    } else {
                        Image(systemName: symbol).foregroundStyle(tint)
                    }
                }
                .frame(width: 18)
                Text(title)
                Spacer(minLength: 8)
                if let detail {
                    Text(detail).font(.system(size: 11)).foregroundStyle(.secondary)
                }
                if checked {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                }
            }
            .font(.system(size: 13))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.primary.opacity(hover ? 0.09 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

// MARK: - Quando

struct WhenPopover: View {
    @Binding var due: Due
    var close: () -> Void

    @State private var text = ""
    @State private var picked = Date()
    @State private var withTime = false
    @State private var time = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date())!
    @FocusState private var fieldFocused: Bool

    private var parsed: Due? { WhenParser.parse(text) }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Image(systemName: "text.cursor").foregroundStyle(.secondary).font(.system(size: 11))
                TextField(L("Scrivi: venerdì alle 9, tra 3 giorni…", "Type: friday at 9, in 3 days…"), text: $text)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .focused($fieldFocused)
                    .onSubmit {
                        if let p = parsed { due = p; close() } else { NSSound.beep() }
                    }
            }
            .padding(.horizontal, 9).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.primary.opacity(0.06)))
            .padding(.bottom, 4)

            if !text.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: parsed == nil ? "questionmark.circle" : "arrow.turn.down.left")
                    Text(parsed?.longLabel ?? L("Non ho capito la data", "I didn't get that date"))
                }
                .font(.system(size: 11.5))
                .foregroundStyle(parsed == nil ? Color.red : Color.secondary)
                .padding(.horizontal, 8).padding(.bottom, 6)
            }

            MenuRow(symbol: "sun.max.fill", tint: .orange, title: L("Oggi", "Today"),
                    detail: nil, checked: isSame(.today())) { set(.today()) }
            MenuRow(symbol: "sunset.fill", tint: .pink, title: L("Stasera", "Tonight"), detail: Due.timeString(Due.tonight().date!)) { set(.tonight()) }
            MenuRow(symbol: "arrow.forward.circle.fill", tint: .teal, title: L("Domani", "Tomorrow"),
                    detail: label(Due.tomorrow()), checked: isSame(.tomorrow())) { set(.tomorrow()) }
            MenuRow(symbol: "beach.umbrella.fill", tint: .cyan, title: L("Questo weekend", "This Weekend"),
                    detail: label(Due.weekend())) { set(.weekend()) }
            MenuRow(symbol: "calendar.badge.clock", tint: .indigo, title: L("Settimana prossima", "Next Week"),
                    detail: label(Due.nextWeek())) { set(.nextWeek()) }

            Divider().padding(.vertical, 6)

            DatePicker("", selection: $picked, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .onChange(of: picked) { _, _ in applyPicker() }

            HStack {
                Toggle(isOn: $withTime) {
                    Label(L("Orario", "Time"), systemImage: "clock").font(.system(size: 12))
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
                .onChange(of: withTime) { _, _ in applyPicker() }
                Spacer()
                if withTime {
                    DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .datePickerStyle(.field)
                        .onChange(of: time) { _, _ in applyPicker() }
                }
            }
            .padding(.horizontal, 6)
            .frame(height: 24)

            Divider().padding(.vertical, 6)

            HStack {
                if due.isSet {
                    Button {
                        due = Due(); close()
                    } label: {
                        Label(L("Togli data", "Clear date"), systemImage: "xmark.circle")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .font(.system(size: 12))
                }
                Spacer()
                Button(L("Fatto", "Done")) { close() }
                    .keyboardShortcut(.defaultAction)
                    .controlSize(.small)
            }
            .padding(.horizontal, 6)
        }
        .padding(10)
        .frame(width: 270)
        .onAppear {
            if let d = due.date {
                picked = d
                withTime = due.hasTime
                if due.hasTime { time = d }
            }
            if !Screenshots.active { fieldFocused = true }
        }
    }

    private func label(_ d: Due) -> String {
        guard let date = d.date else { return "" }
        return Due.shortDay(date)
    }

    private func isSame(_ d: Due) -> Bool {
        guard let a = due.date, let b = d.date, !due.hasTime else { return false }
        return Calendar.current.isDate(a, inSameDayAs: b)
    }

    private func set(_ d: Due) {
        due = d
        close()
    }

    private func applyPicker() {
        let cal = Calendar.current
        var date = cal.startOfDay(for: picked)
        if withTime {
            let h = cal.component(.hour, from: time), m = cal.component(.minute, from: time)
            date = cal.date(bySettingHour: h, minute: m, second: 0, of: date) ?? date
        }
        due = Due(date: date, hasTime: withTime, recurrence: due.recurrence)
    }
}

// MARK: - Liste

struct ListPopover: View {
    @Binding var selection: String?
    let current: String?
    var close: () -> Void
    @EnvironmentObject var store: ReminderStore

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(L("Liste", "Lists"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8).padding(.bottom, 4)
            if store.lists.isEmpty {
                Text(L("Nessuna lista disponibile", "No lists available")).font(.system(size: 12)).foregroundStyle(.secondary).padding(8)
            }
            ScrollView {
                VStack(spacing: 1) {
                    ForEach(store.lists, id: \.calendarIdentifier) { cal in
                        MenuRow(symbol: "circle.fill", tint: .clear, title: cal.title,
                                detail: store.lists.contains { $0.source.sourceIdentifier != cal.source.sourceIdentifier } ? cal.source.title : nil,
                                checked: cal.calendarIdentifier == current,
                                image: colorDot(NSColor(cgColor: cal.cgColor) ?? .systemBlue, size: 11)) {
                            selection = cal.calendarIdentifier
                            close()
                        }
                    }
                }
            }
            .frame(maxHeight: 320)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(8)
        .frame(width: 240)
    }
}

// MARK: - Priorità

struct PriorityPopover: View {
    @Binding var priority: Int
    var close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(L("Priorità", "Priority"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8).padding(.bottom, 4)
            ForEach(Priority.values, id: \.self) { v in
                MenuRow(symbol: v == 0 ? "minus" : "exclamationmark",
                        tint: Priority.color(v), title: Priority.label(v),
                        detail: Priority.marks(v).isEmpty ? nil : Priority.marks(v),
                        checked: v == priority) {
                    priority = v
                    close()
                }
            }
        }
        .padding(8)
        .frame(width: 190)
    }
}
