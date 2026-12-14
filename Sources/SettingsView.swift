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
                    LabeledContent(L("Nuovo promemoria", "New Reminder")) {
                        ShortcutRecorder(shortcut: $shortcuts.quickEntry, conflict: shortcuts.conflicts.contains(1))
                    }
                    LabeledContent(L("Nuovo con Autofill", "New with Autofill")) {
                        ShortcutRecorder(shortcut: $shortcuts.autofill, conflict: shortcuts.conflicts.contains(2))
                    }
                    HStack {
                        Spacer()
                        Button(L("Ripristina predefinite", "Restore Defaults")) { shortcuts.resetToDefaults() }
                            .controlSize(.small)
                    }
                } header: {
                    Text(L("Scorciatoie globali", "Global Shortcuts"))
                } footer: {
                    Text(L("Autofill compila il promemoria con la pagina aperta in Safari, Chrome, Arc, Brave o Edge, l'email selezionata in Mail, il file selezionato nel Finder o il documento aperto in TextEdit, Anteprima, Pages, Numbers e Keynote.",
                           "Autofill fills in the reminder with the page open in Safari, Chrome, Arc, Brave or Edge, the email selected in Mail, the file selected in Finder or the document open in TextEdit, Preview, Pages, Numbers and Keynote."))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Section {
                    Toggle(L("Riconosci date e orari nel titolo", "Recognize dates and times in the title"), isOn: $settings.parseDatesInTitle)
                } header: {
                    Text(L("Linguaggio naturale", "Natural language"))
                } footer: {
                    Text(L("Scrivi \"Dentista mercoledì prossimo alle 10\", \"Regali il giovedì prima di Natale\" o \"Palestra ogni martedì e giovedì alle 19\": la data viene impostata e tolta dal titolo. In italiano e in inglese.",
                           "Type \"Dentist next Wednesday at 10am\", \"Gifts the Thursday before Christmas\" or \"Gym every Tuesday and Thursday at 7pm\": the date is set and removed from the title. In English and Italian."))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Section {
                    Picker(L("Lingua", "Language"), selection: $settings.language) {
                        ForEach(AppLanguage.allCases) { Text($0.title).tag($0) }
                    }
                    Picker(L("Aspetto", "Appearance"), selection: $settings.theme) {
                        ForEach(AppTheme.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Toggle(L("Mostra l'icona nella barra dei menu", "Show icon in the menu bar"), isOn: $settings.showMenuBarIcon)
                    Toggle(L("Attiva le scorciatoie all'avvio del Mac", "Enable shortcuts at login"), isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, on in
                            do {
                                if on { try Agent.loginItem.register() } else { try Agent.loginItem.unregister() }
                            } catch {
                                launchAtLogin = Agent.loginItem.status == .enabled
                            }
                        }
                } header: {
                    Text(L("Generale", "General"))
                } footer: {
                    Text(L("Senza icona l'helper in background usa molta meno memoria (circa 20 MB invece di 60), perché non deve caricare l'interfaccia della barra dei menu.",
                           "Without the icon the background helper uses much less memory (about 20 MB instead of 60), because it doesn't load the menu bar interface."))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    if !settings.showMenuBarIcon {
                        Text(L("Con l'icona nascosta, per tornare qui apri di nuovo Reminders Helper dalla cartella Applicazioni o da Spotlight. Le scorciatoie continuano a funzionare.",
                               "With the icon hidden, open Reminders Helper again from Applications or Spotlight to get back here. The shortcuts keep working."))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    HStack {
                        Text(L("Disattiva le scorciatoie finché non riapri l'app.", "Turn off the shortcuts until you open the app again."))
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                        Spacer()
                        Button(L("Esci da Reminders Helper", "Quit Reminders Helper")) { Shared.post(Shared.quitNote) }
                            .controlSize(.small)
                    }
                }

                Section(L("Accesso", "Access")) {
                    LabeledContent(L("Promemoria", "Reminders")) {
                        if store.hasAccess || Screenshots.active {
                            Label(L("Consentito", "Allowed"), systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        } else if store.status == .notDetermined {
                            Button(L("Consenti…", "Allow…")) { Task { await store.requestAccess() } }
                        } else {
                            Button(L("Apri Impostazioni di Sistema", "Open System Settings")) { openPrivacySettings() }
                        }
                    }
                }

                Section {
                    Text(L("Nel pannello: ↩ aggiunge, ⌘S data, ⌘T oggi, ⌘L lista, esc chiude.",
                           "In the panel: ↩ adds, ⌘S date, ⌘T today, ⌘L list, esc closes."))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 4) {
                            Text(L("Realizzata con Claude da", "Made with Claude by"))
                            Link("Andrea Guida", destination: AppInfo.authorURL)
                            Text("·")
                            Link(L("Codice sorgente", "Source code"), destination: AppInfo.repoURL)
                        }
                        .font(.system(size: 11))
                        Text(L("App indipendente, non affiliata né approvata da Apple Inc. o da Cultured Code GmbH & Co. KG. Promemoria e macOS sono marchi di Apple Inc.; Things è un marchio di Cultured Code.",
                               "Independent app, not affiliated with or endorsed by Apple Inc. or Cultured Code GmbH & Co. KG. Reminders and macOS are trademarks of Apple Inc.; Things is a trademark of Cultured Code."))
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }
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
        HStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 60, height: 60)
            VStack(alignment: .leading, spacing: 2) {
                Text(AppInfo.name).font(.system(size: 17, weight: .semibold))
                Text(L("Aggiungi promemoria da qualsiasi app, al volo.", "Add reminders from any app, in a flash."))
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                Text(L("Versione ", "Version ") + AppInfo.version)
                    .font(.system(size: 11)).foregroundStyle(.tertiary)
            }
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.top, 34)
        .padding(.bottom, 4)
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
                    .frame(minWidth: 110)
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
