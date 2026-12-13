import AppKit

extension KeyShortcut {
    var display: String {
        var s = ""
        if modifierFlags.contains(.control) { s += "⌃" }
        if modifierFlags.contains(.option) { s += "⌥" }
        if modifierFlags.contains(.shift) { s += "⇧" }
        if modifierFlags.contains(.command) { s += "⌘" }
        return s + (key == "Space" ? L("Spazio", "Space") : key)
    }
}

/// Shortcuts as edited in Settings. The Agent registers them and reports conflicts.
@MainActor
final class Shortcuts: ObservableObject {
    static let shared = Shortcuts()

    @Published var quickEntry: KeyShortcut? { didSet { persist() } }
    @Published var autofill: KeyShortcut? { didSet { persist() } }
    @Published private(set) var conflicts: Set<Int> = []

    var isRecording = false {
        didSet { Shared.post(isRecording ? Shared.pauseNote : Shared.resumeNote) }
    }

    private var loading = false

    private init() {
        loading = true
        quickEntry = KeyShortcut.load(KeyShortcut.quickEntryKey, default: .defaultQuickEntry)
        autofill = KeyShortcut.load(KeyShortcut.autofillKey, default: .defaultAutofill)
        loading = false
        readConflicts()
        DistributedNotificationCenter.default().addObserver(forName: Shared.agentNote, object: nil, queue: .main) { _ in
            Task { @MainActor in Shortcuts.shared.readConflicts() }
        }
    }

    func resetToDefaults() {
        quickEntry = .defaultQuickEntry
        autofill = .defaultAutofill
    }

    func readConflicts() {
        Shared.sync()
        conflicts = Set(Shared.defaults.array(forKey: "hotkeyConflicts") as? [Int] ?? [])
    }

    private func persist() {
        guard !loading else { return }
        let d = Shared.defaults
        d.set(true, forKey: "shortcutsSaved")
        d.set(quickEntry.flatMap { try? JSONEncoder().encode($0) }, forKey: KeyShortcut.quickEntryKey)
        d.set(autofill.flatMap { try? JSONEncoder().encode($0) }, forKey: KeyShortcut.autofillKey)
        Shared.sync()
        Shared.post(Shared.settingsNote)
    }
}
