import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @ObservedObject private var shortcuts = Shortcuts.shared
    @ObservedObject private var settings = AppSettings.shared
    @EnvironmentObject var store: ReminderStore
    @State private var launchAtLogin = Agent.loginItem.status == .enabled

    var body: some View {
        VStack(spacing: 0) {
            header
            Form {
                Section {
                    HStack(spacing: 10) {
                        Text(L("Nuovo", "New"))
                        ShortcutRecorder(shortcut: $shortcuts.quickEntry, conflict: shortcuts.conflicts.contains(1))
                        Spacer(minLength: 8)
                        Text("Autofill")
                        ShortcutRecorder(shortcut: $shortcuts.autofill, conflict: shortcuts.conflicts.contains(2))
                    }
                } header: {
                    HStack {
                        Text(L("Scorciatoie globali", "Global Shortcuts"))
                        Spacer()
                        Button(L("Ripristina", "Restore")) { shortcuts.resetToDefaults() }
                            .buttonStyle(.link)
                            .font(.system(size: 11))
                    }
                } footer: {
                    Footnote(L("Nel pannello: ↩ aggiungi · ⌘S data · ⌘T oggi · ⌘L lista · esc chiudi",
                               "In the panel: ↩ add · ⌘S date · ⌘T today · ⌘L list · esc close"))
                }

                Section {
                    Picker(L("Lingua", "Language"), selection: $settings.language) {
                        ForEach(AppLanguage.allCases) { Text($0.title).tag($0) }
                    }
                    Picker(L("Aspetto", "Appearance"), selection: $settings.theme) {
                        ForEach(AppTheme.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Picker(L("Lista predefinita", "Default list"), selection: $settings.defaultListChoice) {
                        Text(L("Come in Promemoria", "Same as Reminders")
                             + (store.defaultList.map { " (\($0.title))" } ?? "")).tag("")
                        Text(L("Ultima usata (per 15 minuti)", "Last used (for 15 minutes)")).tag(AppSettings.lastUsedList)
                        if !store.lists.isEmpty {
                            Divider()
                            ForEach(store.lists, id: \.calendarIdentifier) { cal in
                                Text(cal.title).tag(cal.calendarIdentifier)
                            }
                        }
                        if !settings.defaultListChoice.isEmpty,
                           settings.defaultListChoice != AppSettings.lastUsedList,
                           store.list(id: settings.defaultListChoice) == nil {
                            Text(L("Lista non disponibile", "List not available")).tag(settings.defaultListChoice)
                        }
                    }
                    .help(L("La lista proposta quando apri il pannello. \"Ultima usata\" torna alla predefinita di Promemoria dopo 15 minuti.",
                            "The list suggested when you open the panel. \"Last used\" goes back to the Reminders default after 15 minutes."))
                    Toggle(L("Riconosci date e orari digitati in linguaggio naturale", "Recognize dates and times typed in natural language"),
                           isOn: $settings.parseDatesInTitle)
                        .help(L("\"Dentista mercoledì prossimo alle 10\": la data viene impostata e tolta dal titolo.",
                                "\"Dentist next Wednesday at 10am\": the date is set and removed from the title."))
                    Toggle(L("Attiva le scorciatoie all'avvio del Mac", "Enable shortcuts at login"), isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, on in
                            do {
                                if on { try Agent.loginItem.register() } else { try Agent.loginItem.unregister() }
                            } catch {
                                launchAtLogin = Agent.loginItem.status == .enabled
                            }
                        }
                    Toggle(isOn: $settings.showMenuBarIcon) {
                        Text(L("Mostra l'icona nella barra dei menu", "Show icon in the menu bar"))
                        Text(settings.showMenuBarIcon
                             ? L("Senza icona l'helper ha un consumo di memoria minimo.",
                                 "Without the icon the helper uses minimal memory.")
                             : L("Senza icona l'helper ha un consumo di memoria minimo. Per tornare qui, riapri l'app da Applicazioni o Spotlight.",
                                 "Without the icon the helper uses minimal memory. To get back here, open the app again from Applications or Spotlight."))
                    }
                    HStack {
                        Text(L("Promemoria", "Reminders"))
                        Spacer()
                        if store.hasAccess || Screenshots.active {
                            Label(L("Accesso consentito", "Access allowed"), systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        } else if store.status == .notDetermined {
                            Button(L("Consenti accesso…", "Allow access…")) { Task { await store.requestAccess() } }
                        } else {
                            Button(L("Apri Impostazioni di Sistema", "Open System Settings")) { openPrivacySettings() }
                        }
                        Divider().frame(height: 16).padding(.horizontal, 4)
                        Button(L("Esci", "Quit")) { Shared.post(Shared.quitNote) }
                            .help(L("Esci da Reminders Helper e disattiva le scorciatoie finché non riapri l'app.",
                                    "Quit Reminders Helper and turn off the shortcuts until you open the app again."))
                    }
                } header: {
                    Text(L("Generale", "General"))
                } footer: {
                    Text(L("App indipendente, non affiliata né approvata da Apple Inc. o da Cultured Code GmbH & Co. KG. Promemoria e macOS sono marchi di Apple Inc.; Things è un marchio di Cultured Code.",
                           "Independent app, not affiliated with or endorsed by Apple Inc. or Cultured Code GmbH & Co. KG. Reminders and macOS are trademarks of Apple Inc.; Things is a trademark of Cultured Code."))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
        }
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { store.reload() }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(AppInfo.name).font(.system(size: 15, weight: .semibold))
                    Text(AppInfo.version).font(.system(size: 11)).foregroundStyle(.tertiary)
                }
                HStack(spacing: 4) {
                    Text(L("Realizzata con Claude da", "Made with Claude by"))
                    Link("Andrea Guida", destination: AppInfo.authorURL)
                    Text("·")
                    Link(L("Codice sorgente", "Source code"), destination: AppInfo.repoURL)
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
    }
}

private struct Footnote: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.system(size: 11)).foregroundStyle(.secondary)
    }
}

struct ShortcutRecorder: View {
    @Binding var shortcut: KeyShortcut?
    var conflict = false
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 6) {
            if conflict && !recording {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help(L("Questa combinazione è già usata da un'altra app", "This shortcut is already used by another app"))
            }
            Button {
                recording ? stop() : start()
            } label: {
                Text(recording ? L("Premi i tasti…", "Press keys…") : (shortcut?.display ?? L("Registra", "Record")))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .frame(minWidth: 84)
                    .foregroundStyle(recording ? Color.accentColor : .primary)
            }
            if shortcut != nil && !recording {
                Button { shortcut = nil } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help(L("Rimuovi scorciatoia", "Remove shortcut"))
            }
        }
        .onDisappear { stop() }
    }

    private func start() {
        recording = true
        Shortcuts.shared.isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            if e.keyCode == 53 { stop(); return nil }
            let mods = e.modifierFlags.intersection([.command, .option, .control, .shift])
            let isFKey = KeyShortcut.specialKeys[e.keyCode]?.hasPrefix("F") == true
            if mods.subtracting(.shift).isEmpty && !isFKey {
                NSSound.beep()
                return nil
            }
            shortcut = KeyShortcut(event: e)
            stop()
            return nil
        }
    }

    private func stop() {
        if let m = monitor { NSEvent.removeMonitor(m) }
        monitor = nil
        if recording {
            recording = false
            Shortcuts.shared.isRecording = false
        }
    }
}
