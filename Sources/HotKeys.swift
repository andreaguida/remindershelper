import AppKit
import Carbon.HIToolbox

struct KeyShortcut: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32   // modificatori Carbon
    var key: String         // testo mostrato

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
        if let special = KeyShortcut.specialKeys[event.keyCode] {
            key = special
        } else {
            key = (event.charactersIgnoringModifiers ?? "?").uppercased()
        }
    }

    var modifierFlags: NSEvent.ModifierFlags {
        var f: NSEvent.ModifierFlags = []
        if modifiers & UInt32(cmdKey) != 0 { f.insert(.command) }
        if modifiers & UInt32(optionKey) != 0 { f.insert(.option) }
        if modifiers & UInt32(controlKey) != 0 { f.insert(.control) }
        if modifiers & UInt32(shiftKey) != 0 { f.insert(.shift) }
        return f
    }

    var display: String {
        var s = ""
        let key = self.key == "Space" ? L("Spazio", "Space") : self.key
        if modifiers & UInt32(controlKey) != 0 { s += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { s += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { s += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { s += "⌘" }
        return s + key
    }

    var menuKeyEquivalent: String? {
        if key == "Space" { return " " }
        return key.count == 1 ? key.lowercased() : nil
    }

    static let defaultQuickEntry = KeyShortcut(keyCode: 15, modifiers: UInt32(controlKey | optionKey), key: "R")
    static let defaultAutofill = KeyShortcut(keyCode: 15, modifiers: UInt32(controlKey | optionKey | cmdKey), key: "R")
}

@MainActor
final class Shortcuts: ObservableObject {
    static let shared = Shortcuts()

    @Published var quickEntry: KeyShortcut? { didSet { persist(); onChange?() } }
    @Published var autofill: KeyShortcut? { didSet { persist(); onChange?() } }
    @Published var conflicts: Set<Int> = []
    var isRecording = false { didSet { onChange?() } }
    var onChange: (() -> Void)?

    func resetToDefaults() {
        quickEntry = .defaultQuickEntry
        autofill = .defaultAutofill
    }

    private init() {
        let d = UserDefaults.standard
        if d.object(forKey: "shortcutsSaved") != nil {
            quickEntry = Self.load("quickEntryShortcut")
            autofill = Self.load("autofillShortcut")
        } else {
            quickEntry = .defaultQuickEntry
            autofill = .defaultAutofill
        }
    }

    private static func load(_ key: String) -> KeyShortcut? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(KeyShortcut.self, from: data)
    }

    private func persist() {
        let d = UserDefaults.standard
        d.set(true, forKey: "shortcutsSaved")
        d.set(quickEntry.flatMap { try? JSONEncoder().encode($0) }, forKey: "quickEntryShortcut")
        d.set(autofill.flatMap { try? JSONEncoder().encode($0) }, forKey: "autofillShortcut")
    }
}

/// Scorciatoie globali con le API Carbon: non servono permessi di Accessibilità.
@MainActor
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
            Task { @MainActor in HotKeys.shared.fire(id) }
            return noErr
        }, 1, &spec, nil, nil)
    }
}
