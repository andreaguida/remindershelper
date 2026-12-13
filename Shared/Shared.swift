import AppKit
import Carbon.HIToolbox

/// Shared by the Agent (hotkeys and menu bar icon) and the app (panel and Settings).
enum Shared {
    static let appID = "it.andreaguida.remindershelper"
    static let agentID = "it.andreaguida.remindershelper.agent"
    /// Both processes read and write the app's preferences domain.
    static let defaults: UserDefaults =
        Bundle.main.bundleIdentifier == appID ? .standard : (UserDefaults(suiteName: appID) ?? .standard)

    // Distributed notifications
    static let commandNote = Notification.Name("it.andreaguida.remindershelper.command")       // agent → app
    static let settingsNote = Notification.Name("it.andreaguida.remindershelper.settings")     // app → agent
    static let pauseNote = Notification.Name("it.andreaguida.remindershelper.pauseHotkeys")    // app → agent
    static let resumeNote = Notification.Name("it.andreaguida.remindershelper.resumeHotkeys")  // app → agent
    static let agentNote = Notification.Name("it.andreaguida.remindershelper.agentChanged")    // agent → app
    static let quitNote = Notification.Name("it.andreaguida.remindershelper.quit")             // agent → app

    static func post(_ name: Notification.Name, _ object: String? = nil) {
        DistributedNotificationCenter.default().postNotificationName(name, object: object, userInfo: nil, deliverImmediately: true)
    }

    static func sync() { CFPreferencesAppSynchronize(appID as CFString) }

    static var italian: Bool {
        switch defaults.string(forKey: "language") ?? "system" {
        case "it": return true
        case "en": return false
        default: return (Locale.preferredLanguages.first ?? "en").lowercased().hasPrefix("it")
        }
    }
}

struct KeyShortcut: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32   // Carbon modifiers
    var key: String         // label

    static let specialKeys: [UInt16: String] = [
        49: "Space", 36: "↩", 48: "⇥", 51: "⌫", 117: "⌦", 53: "⎋",
        123: "←", 124: "→", 125: "↓", 126: "↑", 115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
        98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
    ]

    init(keyCode: UInt32, modifiers: UInt32, key: String) {
        self.keyCode = keyCode; self.modifiers = modifiers; self.key = key
    }

    init(event: NSEvent) {
        keyCode = UInt32(event.keyCode)
        let f = event.modifierFlags
        var m: UInt32 = 0
        if f.contains(.command) { m |= UInt32(cmdKey) }
        if f.contains(.option) { m |= UInt32(optionKey) }
        if f.contains(.control) { m |= UInt32(controlKey) }
        if f.contains(.shift) { m |= UInt32(shiftKey) }
        modifiers = m
        key = KeyShortcut.specialKeys[event.keyCode] ?? (event.charactersIgnoringModifiers ?? "?").uppercased()
    }

    var modifierFlags: NSEvent.ModifierFlags {
        var f: NSEvent.ModifierFlags = []
        if modifiers & UInt32(cmdKey) != 0 { f.insert(.command) }
        if modifiers & UInt32(optionKey) != 0 { f.insert(.option) }
        if modifiers & UInt32(controlKey) != 0 { f.insert(.control) }
        if modifiers & UInt32(shiftKey) != 0 { f.insert(.shift) }
        return f
    }

    var menuKeyEquivalent: String? {
        if key == "Space" { return " " }
        return key.count == 1 ? key.lowercased() : nil
    }

    static let defaultQuickEntry = KeyShortcut(keyCode: 15, modifiers: UInt32(controlKey | optionKey), key: "R")
    static let defaultAutofill = KeyShortcut(keyCode: 15, modifiers: UInt32(controlKey | optionKey | shiftKey), key: "R")

    static let quickEntryKey = "quickEntryShortcut"
    static let autofillKey = "autofillShortcut"

    /// Stored shortcut, or the default one if never set. nil = removed by the user.
    static func load(_ key: String, default def: KeyShortcut) -> KeyShortcut? {
        let d = Shared.defaults
        guard d.object(forKey: "shortcutsSaved") != nil else { return def }
        guard let data = d.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(KeyShortcut.self, from: data)
    }
}

/// Global hotkeys through Carbon: no Accessibility permission needed.
final class HotKeys {
    static let shared = HotKeys()
    private var refs: [EventHotKeyRef] = []
    private var handlers: [UInt32: () -> Void] = [:]
    private var installed = false

    func unregisterAll() {
        refs.forEach { UnregisterEventHotKey($0) }
        refs.removeAll()
        handlers.removeAll()
    }

    @discardableResult
    func register(_ s: KeyShortcut, id: UInt32, handler: @escaping () -> Void) -> Bool {
        installIfNeeded()
        var ref: EventHotKeyRef?
        let hkID = EventHotKeyID(signature: OSType(0x524D4850), id: id) // 'RMHP'
        let status = RegisterEventHotKey(s.keyCode, s.modifiers, hkID, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else { return false }
        refs.append(ref)
        handlers[id] = handler
        return true
    }

    func fire(_ id: UInt32) { handlers[id]?() }

    private func installIfNeeded() {
        guard !installed else { return }
        installed = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hk = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &hk)
            let id = hk.id
            DispatchQueue.main.async { HotKeys.shared.fire(id) }
            return noErr
        }, 1, &spec, nil, nil)
    }
}
