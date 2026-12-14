import SwiftUI
import EventKit

private struct HeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct QuickEntryView: View {
    @ObservedObject var model: EntryModel
    @EnvironmentObject var store: ReminderStore
    var onSave: () -> Void
    var onCancel: () -> Void
    var onHeight: (CGFloat) -> Void

    enum Field { case title, notes }
    @FocusState private var focus: Field?
    @State private var showWhen = false
    @State private var showList = false
    @State private var showPriority = false

    private var currentList: EKCalendar? { store.list(id: model.listID) ?? store.defaultList }
    private var canSave: Bool {
        !model.title.trimmingCharacters(in: .whitespaces).isEmpty && (store.hasAccess || model.demoList != nil)
    }
    private var listTitle: String { model.demoList?.title ?? currentList?.title ?? L("Lista", "List") }
    private var listColor: NSColor {
        if let demo = model.demoList { return demo.color }
        return currentList.flatMap { NSColor(cgColor: $0.cgColor) } ?? .systemBlue
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !store.hasAccess && model.demoList == nil { accessBanner }

            // Titolo
            HStack(alignment: .center, spacing: 12) {
                Circle()
                    .strokeBorder(priorityColor.opacity(model.priority == 0 ? 0.45 : 0.9), lineWidth: 1.6)
                    .frame(width: 19, height: 19)
                TextField(L("Nuovo promemoria", "New Reminder"), text: $model.title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 19, weight: .medium))
                    .focused($focus, equals: .title)
                    .onSubmit(onSave)
                if model.priority != 0 {
                    Text(Priority.marks(model.priority))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(priorityColor)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)

            // Note
            TextField(L("Note", "Notes"), text: $model.notes, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 13.5))
                .lineLimit(1...8)
                .focused($focus, equals: .notes)
                .padding(.leading, 51)
                .padding(.trailing, 20)
                .padding(.top, 8)

            // Date recognised in the title
            if let match = model.detected {
                DetectedDateChip(phrase: match.phrase, due: Due(match.result)) {
                    withAnimation(.snappy) { model.ignoreDetectedDate() }
                }
                .padding(.leading, 51).padding(.trailing, 20).padding(.top, 8)
                .transition(.opacity)
            }

            // Autofill
            if model.autofillLoading {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(L("Recupero il contesto…", "Getting context…")).font(.system(size: 12)).foregroundStyle(.secondary)
                }
                .padding(.leading, 51).padding(.top, 12)
                .transition(.opacity)
            }
            if let link = model.link {
                LinkChip(context: link) { withAnimation(.snappy) { model.link = nil } }
                    .padding(.leading, 51).padding(.trailing, 20).padding(.top, 12)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if let err = model.errorMessage {
                Label(err, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
                    .padding(.leading, 51).padding(.top, 10)
            }

            Spacer(minLength: 18).frame(maxHeight: 18)

            bottomBar
        }
        .frame(width: 560)
        .fixedSize(horizontal: false, vertical: true)
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))
        .background(GeometryReader { g in Color.clear.preference(key: HeightKey.self, value: g.size.height) })
        .onPreferenceChange(HeightKey.self) { onHeight($0) }
        .animation(.snappy(duration: 0.2), value: model.link)
        .animation(.snappy(duration: 0.15), value: model.detected?.phrase)
        .animation(.snappy(duration: 0.2), value: model.autofillLoading)
        .onAppear { if !Screenshots.active { DispatchQueue.main.async { focus = .title } } }
        .onExitCommand(perform: onCancel)
        .background {
            // Scorciatoie da tastiera del pannello
            Group {
                Button("") { showWhen = true }.keyboardShortcut("s", modifiers: .command)
                Button("") { model.due = model.due.date.map { Calendar.current.isDateInToday($0) } == true ? Due() : .today() }
                    .keyboardShortcut("t", modifiers: .command)
                Button("") { showList = true }.keyboardShortcut("l", modifiers: .command)
                Button("") { onSave() }.keyboardShortcut(.return, modifiers: .command)
            }
            .opacity(0).allowsHitTesting(false)
        }
    }

    private var priorityColor: Color { Priority.color(model.priority) }

    // MARK: Barra inferiore

    private var bottomBar: some View {
        HStack(spacing: 4) {
            Button { showWhen.toggle() } label: {
                HStack(spacing: 5) {
                    Image(systemName: model.due.symbol)
                        .foregroundStyle(model.due.tint)
                    Text(model.due.label)
                        .foregroundStyle(model.due.isSet ? .primary : .secondary)
                }
            }
            .buttonStyle(PillStyle(active: model.due.isSet))
            .help(L("Quando (⌘S)", "When (⌘S)"))
            .popover(isPresented: $showWhen, arrowEdge: .bottom) {
                WhenPopover(due: $model.due) { showWhen = false }
            }

            Button { showPriority.toggle() } label: {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.circle")
                        .foregroundStyle(model.priority == 0 ? Color.secondary : priorityColor)
                    if model.priority != 0 { Text(Priority.label(model.priority)) }
                }
            }
            .buttonStyle(PillStyle(active: model.priority != 0))
            .help(L("Priorità", "Priority"))
            .popover(isPresented: $showPriority, arrowEdge: .bottom) {
                PriorityPopover(priority: $model.priority) { showPriority = false }
            }

            Spacer()

            Button { showList.toggle() } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color(nsColor: listColor))
                        .frame(width: 9, height: 9)
                    Text(listTitle)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .buttonStyle(PillStyle())
            .help(L("Lista (⌘L)", "List (⌘L)"))
            .popover(isPresented: $showList, arrowEdge: .bottom) {
                ListPopover(selection: $model.listID, current: currentList?.calendarIdentifier) { showList = false }
                    .environmentObject(store)
            }

            Button(action: onSave) {
                Text(L("Aggiungi", "Add"))
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 4)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .disabled(!canSave)
            .padding(.leading, 4)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.primary.opacity(0.035))
        .overlay(alignment: .top) { Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5) }
    }

    private var accessBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.fill").foregroundStyle(.orange)
            Text(store.status == .notDetermined
                 ? L("Consenti a Reminders Helper di accedere ai promemoria.", "Allow Reminders Helper to access your reminders.")
                 : L("Accesso ai promemoria negato. Abilitalo in Impostazioni di Sistema.", "Access to reminders denied. Turn it on in System Settings."))
                .font(.system(size: 12))
            Spacer()
            Button(store.status == .notDetermined ? L("Consenti", "Allow") : L("Apri Impostazioni", "Open Settings")) {
                if store.status == .notDetermined {
                    Task { await store.requestAccess() }
                } else {
                    openPrivacySettings()
                }
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(Color.orange.opacity(0.12))
    }
}

func openPrivacySettings() {
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders") {
        NSWorkspace.shared.open(url)
    }
}

// MARK: - Chip del link (Autofill)

struct LinkChip: View {
    let context: AutofillContext
    var onRemove: () -> Void
    @State private var hover = false

    var body: some View {
        HStack(spacing: 9) {
            if let icon = context.icon {
                Image(nsImage: icon).resizable().frame(width: 20, height: 20)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(context.title.isEmpty ? (context.url?.absoluteString ?? "") : context.title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                Text(context.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 4)
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .opacity(hover ? 1 : 0.6)
            .help(L("Rimuovi il link", "Remove link"))
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(hover ? 0.07 : 0.045)))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5))
        .onHover { hover = $0 }
        .onTapGesture { if let url = context.url { NSWorkspace.shared.open(url) } }
    }
}

// MARK: - Stile dei pulsanti "pillola"

struct PillStyle: ButtonStyle {
    var active = false
    func makeBody(configuration: Configuration) -> some View {
        PillBody(configuration: configuration, active: active)
    }
    private struct PillBody: View {
        let configuration: ButtonStyleConfiguration
        let active: Bool
        @State private var hover = false
        var body: some View {
            configuration.label
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(configuration.isPressed ? 0.14 : hover ? 0.08 : active ? 0.055 : 0))
                )
                .contentShape(Rectangle())
                .onHover { hover = $0 }
        }
    }
}


// MARK: - Date recognised in the title

struct DetectedDateChip: View {
    let phrase: String
    let due: Due
    var onIgnore: () -> Void
    @State private var hover = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: due.symbol)
                .foregroundStyle(due.tint)
                .font(.system(size: 11))
            Text("“\(phrase)”")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.accentColor)
            Image(systemName: "arrow.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.tertiary)
            Text(due.longLabel)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Button(action: onIgnore) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .opacity(hover ? 1 : 0.6)
            .help(L("Non è una data: lascia il testo nel titolo", "Not a date: keep the text in the title"))
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(Capsule().fill(Color.accentColor.opacity(0.08)))
        .onHover { hover = $0 }
    }
}
