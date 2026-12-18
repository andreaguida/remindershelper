import AppKit
import SwiftUI

// MARK: - Lingua

/// Lingua dell'app: segue il sistema (italiano se macOS è in italiano, altrimenti inglese)
/// oppure quella scelta nelle Impostazioni.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, it, en
    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return L("Come il sistema", "Same as system")
        case .it: return "Italiano"
        case .en: return "English"
        }
    }

    var resolvesToItalian: Bool {
        switch self {
        case .it: return true
        case .en: return false
        case .system: return (Locale.preferredLanguages.first ?? "en").lowercased().hasPrefix("it")
        }
    }
}

enum AppTheme: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return L("Automatico", "Automatic")
        case .light: return L("Chiaro", "Light")
        case .dark: return L("Scuro", "Dark")
        }
    }

    var appearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

/// Stato della lingua leggibile da qualsiasi punto (formattazione date, parser).
enum L10n {
    nonisolated(unsafe) static var italian: Bool =
        (AppLanguage(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .system).resolvesToItalian

    static var locale: Locale {
        let sys = Locale.current
        let sysIsItalian = (sys.language.languageCode?.identifier ?? "") == "it"
        if italian { return sysIsItalian ? sys : Locale(identifier: "it_IT") }
        return sysIsItalian ? Locale(identifier: "en_US") : sys
    }
}

/// Testo nella lingua corrente.
func L(_ it: String, _ en: String) -> String { L10n.italian ? it : en }

// MARK: - Preferenze

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()
    private let d = UserDefaults.standard

    @Published var language: AppLanguage {
        didSet {
            d.set(language.rawValue, forKey: "language")
            L10n.italian = language.resolvesToItalian
            // I testi di sistema (menu standard, pulsanti) seguono AppleLanguages dal riavvio successivo
            switch language {
            case .system: d.removeObject(forKey: "AppleLanguages")
            case .it: d.set(["it"], forKey: "AppleLanguages")
            case .en: d.set(["en"], forKey: "AppleLanguages")
            }
            Shared.sync()
            Shared.post(Shared.settingsNote)
            onChange?()
        }
    }

    @Published var theme: AppTheme {
        didSet {
            d.set(theme.rawValue, forKey: "theme")
            NSApp.appearance = theme.appearance
        }
    }

    @Published var showMenuBarIcon: Bool {
        didSet {
            d.set(showMenuBarIcon, forKey: "showMenuBarIcon")
            Shared.sync()
            Shared.post(Shared.settingsNote)
            onChange?()
        }
    }

    @Published var parseDatesInTitle: Bool {
        didSet { d.set(parseDatesInTitle, forKey: "parseDatesInTitle") }
    }

    /// Lista proposta nel pannello: "" = la predefinita di Promemoria,
    /// `AppSettings.lastUsedList` = l'ultima usata (per 15 minuti), altrimenti l'id di una lista.
    static let lastUsedList = "@last"
    @Published var defaultListChoice: String {
        didSet { d.set(defaultListChoice, forKey: "defaultListChoice") }
    }

    var onChange: (() -> Void)?

    private init() {
        language = AppLanguage(rawValue: d.string(forKey: "language") ?? "") ?? .system
        theme = AppTheme(rawValue: d.string(forKey: "theme") ?? "") ?? .system
        showMenuBarIcon = d.object(forKey: "showMenuBarIcon") as? Bool ?? false
        parseDatesInTitle = d.object(forKey: "parseDatesInTitle") as? Bool ?? true
        defaultListChoice = d.string(forKey: "defaultListChoice") ?? ""
        L10n.italian = language.resolvesToItalian
    }

    func applyTheme() { NSApp.appearance = theme.appearance }
}

/// Avvolge ogni finestra: quando cambia la lingua ricostruisce la vista
/// e passa il locale giusto a calendari e selettori di data.
struct Localized<Content: View>: View {
    @ObservedObject private var settings = AppSettings.shared
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        content
            .id(settings.language)
            .environment(\.locale, L10n.locale)
    }
}

enum AppInfo {
    static let name = "Reminders Helper"
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }
    static let repoURL = URL(string: "https://github.com/andreaguida/remindershelper")!
    static let authorURL = URL(string: "https://andreaguida.me")!
}
