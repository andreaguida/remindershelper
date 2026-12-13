import AppKit

/// Reminders Helper Agent: always running, tiny. It owns the global shortcuts and the
/// menu bar icon, and opens the Reminders Helper app (panel and Settings) only when needed.
@main
final class Agent: NSObject, NSApplicationDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = Agent()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    private var statusItem: NSStatusItem?
    private var paused = false

    private func L(_ it: String, _ en: String) -> String { Shared.italian ? it : en }

    /// The agent lives in "Reminders Helper.app/Contents/Library/LoginItems/".
    private var mainAppURL: URL {
        Bundle.main.bundleURL
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Only one agent at a time
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: Shared.agentID)
            .filter { $0 != NSRunningApplication.current }
        if !others.isEmpty { NSApp.terminate(nil); return }

        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(self, selector: #selector(settingsChanged), name: Shared.settingsNote, object: nil)
        dnc.addObserver(self, selector: #selector(pause), name: Shared.pauseNote, object: nil)
        dnc.addObserver(self, selector: #selector(resume), name: Shared.resumeNote, object: nil)
        reload()
    }

    @objc private func settingsChanged() { reload() }
    @objc private func pause() { paused = true; reload() }
    @objc private func resume() { paused = false; reload() }

    private func reload() {
        Shared.sync()
        let hk = HotKeys.shared
        hk.unregisterAll()
        let quick = KeyShortcut.load(KeyShortcut.quickEntryKey, default: .defaultQuickEntry)
        let auto = KeyShortcut.load(KeyShortcut.autofillKey, default: .defaultAutofill)
        var conflicts: [Int] = []
        if !paused {
            if let quick, !hk.register(quick, id: 1, handler: { [weak self] in self?.newReminder(autofill: false) }) {
                conflicts.append(1)
            }
            if let auto, !hk.register(auto, id: 2, handler: { [weak self] in self?.newReminder(autofill: true) }) {
                conflicts.append(2)
            }
        }
        if Shared.defaults.array(forKey: "hotkeyConflicts") as? [Int] != conflicts {
            Shared.defaults.set(conflicts, forKey: "hotkeyConflicts")
            Shared.sync()
            Shared.post(Shared.agentNote)
        }
        updateStatusItem(quick: quick, auto: auto)
    }

    // MARK: Menu bar

    private func updateStatusItem(quick: KeyShortcut?, auto: KeyShortcut?) {
        let show = Shared.defaults.object(forKey: "showMenuBarIcon") as? Bool ?? true
        guard show else {
            if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
            statusItem = nil
            return
        }
        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            let img = NSImage(systemSymbolName: "checklist", accessibilityDescription: "Reminders Helper")
            img?.isTemplate = true
            item.button?.image = img
            statusItem = item
        }
        let menu = NSMenu()
        let newItem = NSMenuItem(title: L("Nuovo promemoria", "New Reminder"), action: #selector(menuNew), keyEquivalent: "")
        apply(quick, to: newItem)
        menu.addItem(newItem)
        let autoItem = NSMenuItem(title: L("Nuovo con Autofill", "New with Autofill"), action: #selector(menuAutofill), keyEquivalent: "")
        apply(auto, to: autoItem)
        menu.addItem(autoItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: L("Apri Promemoria", "Open Reminders"), action: #selector(openReminders), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: L("Impostazioni…", "Settings…"), action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: L("Esci da Reminders Helper", "Quit Reminders Helper"), action: #selector(quit), keyEquivalent: "q"))
        for item in menu.items where item.action != nil { item.target = self }
        statusItem?.menu = menu
    }

    private func apply(_ s: KeyShortcut?, to item: NSMenuItem) {
        guard let s, let eq = s.menuKeyEquivalent else { return }
        item.keyEquivalent = eq
        item.keyEquivalentModifierMask = s.modifierFlags
    }

    @objc private func menuNew() { newReminder(autofill: false) }
    @objc private func menuAutofill() { newReminder(autofill: true) }

    @objc private func openReminders() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.reminders") {
            NSWorkspace.shared.openApplication(at: url, configuration: .init())
        }
    }

    @objc private func openSettings() { launchApp(["--settings"], activate: true) }

    @objc private func quit() {
        Shared.post(Shared.quitNote)
        NSApp.terminate(nil)
    }

    // MARK: Opening the app

    private func newReminder(autofill: Bool) {
        var args = ["--panel"]
        if autofill, let front = NSWorkspace.shared.frontmostApplication,
           front.bundleIdentifier != Shared.appID {
            args += ["--autofill", String(front.processIdentifier)]
        }
        launchApp(args, activate: false)
    }

    private func launchApp(_ args: [String], activate: Bool) {
        if NSRunningApplication.runningApplications(withBundleIdentifier: Shared.appID)
            .contains(where: { !$0.isTerminated }) {
            Shared.post(Shared.commandNote, args.joined(separator: " "))
            return
        }
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.arguments = args
        cfg.activates = activate
        cfg.addsToRecentItems = false
        cfg.createsNewApplicationInstance = false
        NSWorkspace.shared.openApplication(at: mainAppURL, configuration: cfg)
    }
}
