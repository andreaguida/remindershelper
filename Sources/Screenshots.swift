import AppKit
import SwiftUI

/// Generates the README screenshots with demo content (no real lists or reminders):
/// "Reminders Helper.app/Contents/MacOS/RemindersHelper" --screenshots <folder>
@MainActor
enum Screenshots {
    static var active = false

    static func run(to dir: URL, store: ReminderStore) {
        active = true
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        Task { @MainActor in
            for lang in ["en", "it"] {
                for theme in ["light", "dark"] {
                    L10n.italian = lang == "it"
                    let appearance = NSAppearance(named: theme == "light" ? .aqua : .darkAqua)!
                    let suffix = "\(lang)-\(theme)"

                    let panel = QuickEntryView(model: demoModel(), onSave: {}, onCancel: {}, onHeight: { _ in })
                        .environmentObject(store)
                        .environment(\.locale, L10n.locale)
                    await shot(AnyView(panel), appearance, dir.appendingPathComponent("panel-\(suffix).png"))

                    let when = WhenPopover(due: .constant(demoDue), close: {})
                        .background(Color(nsColor: .windowBackgroundColor))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .environment(\.locale, L10n.locale)
                    await shot(AnyView(when), appearance, dir.appendingPathComponent("when-\(suffix).png"))

                    let settings = SettingsView()
                        .environmentObject(store)
                        .background(Color(nsColor: .windowBackgroundColor))
                        .environment(\.locale, L10n.locale)
                    await shot(AnyView(settings), appearance, dir.appendingPathComponent("settings-\(suffix).png"))
                }
            }
            NSApp.terminate(nil)
        }
    }

    private static var demoDue: Due {
        let cal = Calendar.current
        let d = cal.date(bySettingHour: 9, minute: 0, second: 0, of: cal.date(byAdding: .day, value: 1, to: Date())!)
        return Due(date: d, hasTime: true)
    }

    private static func demoModel() -> EntryModel {
        let m = EntryModel()
        let it = L10n.italian
        m.title = it ? "Leggere la tecnica del pomodoro domani alle 9" : "Read about the Pomodoro Technique tomorrow at 9am"
        m.notes = it ? "Spunti per l'articolo di venerdì" : "Ideas for Friday's article"
        m.priority = 5
        m.demoList = (it ? "Letture" : "Reading", .systemOrange)
        let icon = NSImage(systemSymbolName: "globe", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 16, weight: .regular).applying(.init(paletteColors: [.systemBlue])))
        m.link = AutofillContext(
            title: it ? "Tecnica del pomodoro - Wikipedia" : "Pomodoro Technique - Wikipedia",
            url: URL(string: it ? "https://it.wikipedia.org/wiki/Tecnica_del_pomodoro"
                                : "https://en.wikipedia.org/wiki/Pomodoro_Technique"),
            appName: "Browser", icon: icon)
        return m
    }

    private static func shot(_ view: AnyView, _ appearance: NSAppearance, _ url: URL) async {
        let host = NSHostingView(rootView: view)
        host.appearance = appearance
        let win = NSWindow(contentRect: NSRect(x: -10000, y: -10000, width: 600, height: 400),
                           styleMask: .borderless, backing: .buffered, defer: false)
        win.isOpaque = false
        win.backgroundColor = .clear
        win.appearance = appearance
        win.contentView = host
        win.setContentSize(host.fittingSize)
        win.orderFrontRegardless()
        try? await Task.sleep(nanoseconds: 700_000_000)
        win.setContentSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        win.makeFirstResponder(nil)
        try? await Task.sleep(nanoseconds: 300_000_000)

        let b = host.bounds
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(b.width * 2), pixelsHigh: Int(b.height * 2),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        rep.size = b.size
        host.cacheDisplay(in: b, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
        win.orderOut(nil)
    }
}
