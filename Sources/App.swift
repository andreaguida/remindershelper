import AppKit
import SwiftUI
import Darwin

/// Returns freed heap pages to the system, so the app stays light while idle.
@MainActor
func trimMemory(after delay: Double = 0.5) {
    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
        malloc_zone_pressure_relief(nil, 0)
    }
}

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    private var statusItem: NSStatusItem?
    let store = ReminderStore()
    private lazy var quickEntry = QuickEntryController(store: store)
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppSettings.shared.applyTheme()

        if let i = CommandLine.arguments.firstIndex(of: "--screenshots"), i + 1 < CommandLine.arguments.count {
            Screenshots.run(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]), store: store)
            return
        }

        AppSettings.shared.onChange = { [weak self] in
            self?.updateStatusItem()
            self?.updateSettingsTitle()
        }
        Shortcuts.shared.onChange = { [weak self] in self?.registerHotKeys() }
        updateStatusItem()
        registerHotKeys()
        Task { await store.requestAccess() }

        if !UserDefaults.standard.bool(forKey: "didLaunchBefore") {
            UserDefaults.standard.set(true, forKey: "didLaunchBefore")
            openSettings()
        }
        trimMemory(after: 3)
    }

    func windowWillClose(_ notification: Notification) {
        guard (notification.object as? NSWindow) === settingsWindow else { return }
        // Free the whole SwiftUI view tree of Settings once the window is gone
        DispatchQueue.main.async { [weak self] in
            self?.settingsWindow?.contentViewController = nil
            self?.settingsWindow = nil
            trimMemory()
        }
    }

    /// Riaprendo l'app (Finder, Spotlight, Launchpad) si aprono le Impostazioni:
    /// è l'unico modo di raggiungerle quando l'icona nella barra dei menu è nascosta.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return false
    }

    // MARK: Barra dei menu

    private func updateStatusItem() {
        guard AppSettings.shared.showMenuBarIcon else {
            if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
            statusItem = nil
            return
        }
        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            let img = NSImage(systemSymbolName: "checklist", accessibilityDescription: AppInfo.name)
            img?.isTemplate = true
            item.button?.image = img
            statusItem = item
        }
        rebuildMenu()
    }

    private func rebuildMenu() {
        guard let statusItem else { return }
        let menu = NSMenu()
        let s = Shortcuts.shared

        let newItem = NSMenuItem(title: L("Nuovo promemoria", "New Reminder"), action: #selector(newEmpty), keyEquivalent: "")
        apply(s.quickEntry, to: newItem)
        newItem.image = NSImage(systemSymbolName: "plus.circle", accessibilityDescription: nil)
        menu.addItem(newItem)

        let autoItem = NSMenuItem(title: L("Nuovo con Autofill", "New with Autofill"), action: #selector(newAutofill), keyEquivalent: "")
        apply(s.autofill, to: autoItem)
        autoItem.image = NSImage(systemSymbolName: "wand.and.sparkles", accessibilityDescription: nil)
        menu.addItem(autoItem)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: L("Apri Promemoria", "Open Reminders"), action: #selector(openRemindersApp), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: L("Impostazioni…", "Settings…"), action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(.separator())
        let quit = NSMenuItem(title: L("Esci da Reminders Helper", "Quit Reminders Helper"),
                              action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)

        for item in menu.items where item.target == nil && item.action != nil {
            item.target = self
        }
        statusItem.menu = menu
    }

    private func apply(_ shortcut: KeyShortcut?, to item: NSMenuItem) {
        guard let shortcut, let eq = shortcut.menuKeyEquivalent else { return }
        item.keyEquivalent = eq
        item.keyEquivalentModifierMask = shortcut.modifierFlags
    }

    private func registerHotKeys() {
        let hk = HotKeys.shared
        hk.unregisterAll()
        let s = Shortcuts.shared
        var conflicts = Set<Int>()
        if !s.isRecording {
            if let q = s.quickEntry,
               !hk.register(q, id: 1, handler: { [weak self] in self?.quickEntry.show(autofill: false) }) {
                conflicts.insert(1)
            }
            if let a = s.autofill,
               !hk.register(a, id: 2, handler: { [weak self] in self?.quickEntry.show(autofill: true) }) {
                conflicts.insert(2)
            }
        }
        if s.conflicts != conflicts { s.conflicts = conflicts }
        rebuildMenu()
    }

    // MARK: Azioni

    @objc private func newEmpty() { quickEntry.show(autofill: false) }
    @objc private func newAutofill() { quickEntry.show(autofill: true) }

    @objc private func openRemindersApp() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.reminders") {
            NSWorkspace.shared.openApplication(at: url, configuration: .init())
        }
    }

    @objc func openSettings() {
        if settingsWindow == nil {
            let host = NSHostingController(rootView: Localized { SettingsView() }.environmentObject(store))
            let w = NSWindow(contentViewController: host)
            w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true
            w.isReleasedWhenClosed = false
            w.delegate = self
            settingsWindow = w
            updateSettingsTitle()
            w.center()
        }
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    private func updateSettingsTitle() {
        settingsWindow?.title = L("Impostazioni di Reminders Helper", "Reminders Helper Settings")
    }
}

// MARK: - Pannello Quick Entry

final class QuickEntryPanel: NSPanel {
    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 560, height: 180),
                   styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .floating
        isMovableByWindowBackground = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .utilityWindow
        becomesKeyOnlyIfNeeded = false
        worksWhenModal = true
    }
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class QuickEntryController {
    let store: ReminderStore
    private var panel: QuickEntryPanel?
    private var model: EntryModel?
    private var previousApp: NSRunningApplication?
    private var keyMonitor: Any?
    private var topY: CGFloat = 0

    init(store: ReminderStore) { self.store = store }

    func show(autofill: Bool) {
        let front = NSWorkspace.shared.frontmostApplication
        if front?.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApp = front
        }

        let model = EntryModel()
        model.listID = store.preferredListID()
        self.model = model

        let panel = self.panel ?? QuickEntryPanel()
        self.panel = panel

        let root = Localized {
            QuickEntryView(
                model: model,
                onSave: { [weak self] in self?.save() },
                onCancel: { [weak self] in self?.close() },
                onHeight: { [weak self] h in self?.resize(to: h) }
            )
        }
        .environmentObject(store)

        let host = NSHostingView(rootView: AnyView(root))
        host.sizingOptions = []
        panel.contentView = host

        let height = max(host.fittingSize.height, 150)
        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        let vf = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        topY = vf.maxY - vf.height * 0.2
        panel.setFrame(NSRect(x: vf.midX - 280, y: topY - height, width: 560, height: height), display: true)

        installKeyMonitor()
        panel.orderFrontRegardless()
        panel.makeKey()

        if !store.hasAccess {
            Task { await store.requestAccess() }
        }

        if autofill, let app = previousApp {
            model.autofillLoading = true
            Autofill.capture(app: app) { [weak model] ctx in
                model?.apply(ctx)
            }
        }
    }

    private func resize(to height: CGFloat) {
        guard let panel, height > 10 else { return }
        var f = panel.frame
        if abs(f.height - height) < 0.5 { return }
        f.origin.y = (panel.isVisible ? f.maxY : topY) - height
        f.size.height = height
        panel.setFrame(f, display: true, animate: false)
        panel.invalidateShadow()
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let panel = self.panel, panel.isVisible, event.window === panel else { return event }
            if event.keyCode == 53 { // Esc
                self.close()
                return nil
            }
            return event
        }
    }

    func save() {
        guard let model else { return }
        let title = model.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            NSSound.beep()
            return
        }
        let notes = model.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try store.add(title: title, notes: notes, url: model.link?.url, due: model.due,
                          priority: model.priority, listID: model.listID)
            close()
        } catch {
            model.errorMessage = error.localizedDescription
        }
    }

    func close() {
        panel?.orderOut(nil)
        model = nil
        if NSApp.isActive, let previousApp, !previousApp.isTerminated {
            previousApp.activate()
        }
        // Destroy the panel and its SwiftUI tree: it's rebuilt in a few ms next time
        DispatchQueue.main.async { [weak self] in
            guard let self, let panel = self.panel, !panel.isVisible else { return }
            panel.contentView = nil
            self.panel = nil
            trimMemory()
        }
    }
}
