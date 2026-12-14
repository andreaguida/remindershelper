import SwiftUI
import ServiceManagement

struct SettingsView: View {
    enum Tab: Hashable { case general, shortcuts, about }
    @State private var tab: Tab = .general

    var body: some View {
        TabView(selection: $tab) {
            GeneralTab()
                .tabItem { Label(L("Generale", "General"), systemImage: "gearshape") }
                .tag(Tab.general)
            ShortcutsTab()
                .tabItem { Label(L("Scorciatoie", "Shortcuts"), systemImage: "keyboard") }
                .tag(Tab.shortcuts)
            AboutTab()
                .tabItem { Label(L("Info", "About"), systemImage: "info.circle") }
                .tag(Tab.about)
        }
        .frame(width: 500)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct Footnote: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.system(size: 11)).foregroundStyle(.secondary)
    }
}

// MARK: - Generale

private struct GeneralTab: View {
    @ObservedObject private var settings = AppSettings.shared
    @EnvironmentObject var store: ReminderStore
    @State private var launchAtLogin = Agent.loginItem.status == .enabled

    var body: some View {
        Form {
            Section {
                Picker(L("Lingua", "Language"), selection: $settings.language) {
                    ForEach(AppLanguage.allCases) { Text($0.title).tag($0) }
                }
                Picker(L("Aspetto", "Appearance"), selection: $settings.theme) {
                    ForEach(AppTheme.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle(L("Riconosci date e orari nel titolo", "Recognize dates and times in the title"),
                       isOn: $settings.parseDatesInTitle)
                    .help(L("\"Dentista mercoledì prossimo alle 10\": la data viene impostata e tolta dal titolo.",
                            "\"Dentist next Wednesday at 10am\": the date is set and removed from the title."))
            }

            Section {
                Toggle(L("Attiva le scorciatoie all'avvio del Mac", "Enable shortcuts at login"), isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in
                        do {
                            if on { try Agent.loginItem.register() } else { try Agent.loginItem.unregister() }
                        } catch {
                            launchAtLogin = Agent.loginItem.status == .enabled
                        }
                    }
                Toggle(L("Mostra l'icona nella barra dei menu", "Show icon in the menu bar"), isOn: $settings.showMenuBarIcon)
            } footer: {
                Footnote(settings.showMenuBarIcon
                    ? L("Senza icona l'helper usa circa 20 MB di memoria invece di 60.",
                        "Without the icon the helper uses about 20 MB of memory instead of 60.")
                    : L("Per tornare qui, riapri Reminders Helper da Applicazioni o Spotlight.",
                        "To get back here, open Reminders Helper again from Applications or Spotlight."))
            }

            Section {
                LabeledContent(L("Accesso a Promemoria", "Access to Reminders")) {
                    if store.hasAccess || Screenshots.active {
                        Label(L("Consentito", "Allowed"), systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else if store.status == .notDetermined {
                        Button(L("Consenti…", "Allow…")) { Task { await store.requestAccess() } }
                    } else {
                        Button(L("Apri Impostazioni di Sistema", "Open System Settings")) { openPrivacySettings() }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { store.reload() }
    }
}

// MARK: - Scorciatoie

private struct ShortcutsTab: View {
    @ObservedObject private var shortcuts = Shortcuts.shared

    var body: some View {
        Form {
            Section {
                LabeledContent(L("Nuovo promemoria", "New Reminder")) {
                    ShortcutRecorder(shortcut: $shortcuts.quickEntry, conflict: shortcuts.conflicts.contains(1))
                }
                LabeledContent(L("Nuovo con Autofill", "New with Autofill")) {
                    ShortcutRecorder(shortcut: $shortcuts.autofill, conflict: shortcuts.conflicts.contains(2))
                }
            } footer: {
                HStack(alignment: .top) {
                    Footnote(L("Autofill compila il promemoria con la pagina del browser, l'email selezionata in Mail, il file nel Finder o il documento aperto.",
                               "Autofill fills in the reminder with the browser page, the email selected in Mail, the file in Finder or the open document."))
                    Spacer()
                    Button(L("Ripristina", "Restore")) { shortcuts.resetToDefaults() }
                        .controlSize(.small)
                }
            }
            Section {
                LabeledContent(L("Nel pannello", "In the panel")) {
                    Text(L("↩ aggiungi · ⌘S data · ⌘T oggi · ⌘L lista · esc chiudi",
                           "↩ add · ⌘S date · ⌘T today · ⌘L list · esc close"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Info

private struct AboutTab: View {
    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 72, height: 72)
            VStack(spacing: 3) {
                Text(AppInfo.name).font(.system(size: 17, weight: .semibold))
                Text(L("Versione ", "Version ") + AppInfo.version)
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
            HStack(spacing: 4) {
                Text(L("Realizzata con Claude da", "Made with Claude by"))
                Link("Andrea Guida", destination: AppInfo.authorURL)
                Text("·")
                Link(L("Codice sorgente", "Source code"), destination: AppInfo.repoURL)
            }
            .font(.system(size: 12))
            Text(L("App indipendente, non affiliata né approvata da Apple Inc. o da Cultured Code GmbH & Co. KG. Promemoria e macOS sono marchi di Apple Inc.; Things è un marchio di Cultured Code.",
                   "Independent app, not affiliated with or endorsed by Apple Inc. or Cultured Code GmbH & Co. KG. Reminders and macOS are trademarks of Apple Inc.; Things is a trademark of Cultured Code."))
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 30)
            Button(L("Esci da Reminders Helper", "Quit Reminders Helper")) { Shared.post(Shared.quitNote) }
                .help(L("Disattiva le scorciatoie finché non riapri l'app.", "Turns off the shortcuts until you open the app again."))
                .padding(.top, 4)
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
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
