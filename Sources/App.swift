import AppKit
import SwiftUI
import Darwin
import ServiceManagement

/// Returns freed heap pages to the system, so the app stays light while idle.
@MainActor
func trimMemory(after delay: Double = 0.5) {
    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
        malloc_zone_pressure_relief(nil, 0)
    }
}

/// Controls the always-running Agent (shortcuts and menu bar icon).
enum Agent {
    static var url: URL {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Library/LoginItems/Reminders Helper Agent.app")
    }
    static var loginItem: SMAppService { SMAppService.loginItem(identifier: Shared.agentID) }

    static var isRunning: Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: Shared.agentID).contains { !$0.isTerminated }
    }

    static func ensureRunning(then done: (() -> Void)? = nil) {
        guard !isRunning else { done?(); return }
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.activates = false
        cfg.addsToRecentItems = false
        NSWorkspace.shared.openApplication(at: url, configuration: cfg) { _, error in
            if let error { NSLog("Reminders Helper: could not start the agent: \(error)") }
            DispatchQueue.main.async { done?() }
        }
    }
}

/// The app with the interface. The Agent opens it with "--panel" or "--settings" when needed,
/// and it quits by itself shortly after its windows close, so it uses no memory while idle.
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

    let store = ReminderStore()
    private lazy var quickEntry = QuickEntryController(store: store) { [weak self] in self?.scheduleQuit() }
    private var settingsWindow: NSWindow?
    private var quitTimer: Timer?

    /// How long the app stays open after the last window closes (a second shortcut press is then instant).
    private let idleSeconds: TimeInterval = 20

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppSettings.shared.applyTheme()
        NSApp.mainMenu = Self.editMenu()
        let args = CommandLine.arguments

        if let i = args.firstIndex(of: "--screenshots"), i + 1 < args.count {
            Screenshots.run(to: URL(fileURLWithPath: args[i + 1]), store: store)
            return
        }

        AppSettings.shared.onChange = { [weak self] in self?.updateSettingsTitle() }
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(self, selector: #selector(command(_:)), name: Shared.commandNote, object: nil)
        dnc.addObserver(self, selector: #selector(quitNow), name: Shared.quitNote, object: nil)

        // First launch: start the shortcuts at login too, like any helper
        if !UserDefaults.standard.bool(forKey: "agentLoginItemSet") {
            UserDefaults.standard.set(true, forKey: "agentLoginItemSet")
            UserDefaults.standard.set(true, forKey: "didLaunchBefore")
            try? Agent.loginItem.register()
        }
        // Up to 1.0.2 the whole app was the login item: the Agent takes its place
        if SMAppService.mainApp.status == .enabled { try? SMAppService.mainApp.unregister() }
        if args.contains("--start-agent") {
            Agent.ensureRunning { NSApp.terminate(nil) }
            return
        }
        Agent.ensureRunning()
        handle(args)
        if !args.contains("--panel") && !args.contains("--settings") {
            // Opened from Finder, Spotlight or Launchpad
            openSettings()
        }
    }

    /// Opening the app again from Finder or Spotlight shows Settings
    /// (the only way to reach them when the menu bar icon is hidden).
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return false
    }

    @objc private func command(_ note: Notification) {
        let args = (note.object as? String)?.split(separator: " ").map(String.init) ?? []
        handle(args)
    }

    private func handle(_ args: [String]) {
        if args.contains("--settings") { openSettings() }
        if args.contains("--panel") {
            quitTimer?.invalidate()
            var app: NSRunningApplication?
            if let i = args.firstIndex(of: "--autofill") {
                if i + 1 < args.count, let pid = pid_t(args[i + 1]) {
                    app = NSRunningApplication(processIdentifier: pid)
                } else if let front = NSWorkspace.shared.frontmostApplication,
                          front.bundleIdentifier != Bundle.main.bundleIdentifier {
                    // The light agent doesn't know the front app: we weren't activated, so it's still in front
                    app = front
                }
            }
            quickEntry.show(autofillFrom: app)
        }
    }

    @objc private func quitNow() { NSApp.terminate(nil) }

    /// The app has no visible menu bar, but ⌘A, ⌘C, ⌘V, ⌘X and ⌘Z only work through an Edit menu.
    static func editMenu() -> NSMenu {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(NSMenuItem(title: L("Chiudi finestra", "Close Window"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        appItem.submenu = appMenu
        main.addItem(appItem)
        let editItem = NSMenuItem()
        let edit = NSMenu(title: L("Modifica", "Edit"))
        edit.addItem(NSMenuItem(title: L("Annulla", "Undo"), action: Selector(("undo:")), keyEquivalent: "z"))
        let redo = NSMenuItem(title: L("Ripeti", "Redo"), action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(redo)
        edit.addItem(.separator())
        edit.addItem(NSMenuItem(title: L("Taglia", "Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        edit.addItem(NSMenuItem(title: L("Copia", "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        edit.addItem(NSMenuItem(title: L("Incolla", "Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        edit.addItem(NSMenuItem(title: L("Seleziona tutto", "Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editItem.submenu = edit
        main.addItem(editItem)
        return main
    }

    private func scheduleQuit() {
        quitTimer?.invalidate()
        quitTimer = Timer.scheduledTimer(withTimeInterval: idleSeconds, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.settingsWindow == nil, !self.quickEntry.isVisible else { return }
                NSApp.terminate(nil)
            }
        }
    }

    // MARK: Settings

    @objc func openSettings() {
        quitTimer?.invalidate()
        if settingsWindow == nil {
            let host = NSHostingController(rootView: Localized { SettingsView() }.environmentObject(store))
            host.sizingOptions = [.preferredContentSize]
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

    func windowWillClose(_ notification: Notification) {
        guard (notification.object as? NSWindow) === settingsWindow else { return }
        DispatchQueue.main.async { [weak self] in
            self?.settingsWindow?.contentViewController = nil
            self?.settingsWindow = nil
            self?.scheduleQuit()
        }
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

    /// Standard editing keys, handled here too because the app is usually not active
    /// (the panel takes the keyboard without activating it), so the Edit menu may not see them.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        var action: Selector?
        if mods == .command {
            switch key {
            case "a": action = #selector(NSText.selectAll(_:))
            case "c": action = #selector(NSText.copy(_:))
            case "v": action = #selector(NSText.paste(_:))
            case "x": action = #selector(NSText.cut(_:))
            case "z": action = Selector(("undo:"))
            default: break
            }
        } else if mods == [.command, .shift], key == "z" {
            action = Selector(("redo:"))
        }
        if let action, NSApp.sendAction(action, to: nil, from: self) { return true }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class QuickEntryController {
    let store: ReminderStore
    private var panel: QuickEntryPanel?
    private var model: EntryModel?
    private var previousApp: NSRunningApplication?
    private var keyMonitor: Any?
    private var topY: CGFloat = 0

    private let onClosed: () -> Void

    init(store: ReminderStore, onClosed: @escaping () -> Void) {
        self.store = store
        self.onClosed = onClosed
    }

    var isVisible: Bool { panel?.isVisible ?? false }

    func show(autofillFrom autofillApp: NSRunningApplication?) {
        let front = autofillApp ?? NSWorkspace.shared.frontmostApplication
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
        // Right after a cold launch the window server may not give the panel the keyboard yet:
        // ask again once the app has finished launching
        for delay in [0.05, 0.2, 0.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak panel] in
                guard let panel, panel.isVisible, !panel.isKeyWindow else { return }
                panel.makeKey()
            }
        }

        if !store.hasAccess {
            Task { await store.requestAccess() }
        }

        if let app = autofillApp {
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
        let title = model.titleToSave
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
            self.onClosed()
        }
    }
}
