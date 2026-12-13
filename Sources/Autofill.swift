import AppKit

struct AutofillContext: Equatable {
    var title: String
    var url: URL?
    var appName: String
    var icon: NSImage?
    var subtitle: String {
        guard let url else { return appName }
        if url.isFileURL { return url.deletingLastPathComponent().path.replacingOccurrences(of: NSHomeDirectory(), with: "~") }
        if url.scheme == "message" { return L("Email in Mail", "Email in Mail") }
        return url.host() ?? url.absoluteString
    }
}

/// Reads the context of the frontmost app (web page, email, file or document).
enum Autofill {
    static let chromium: Set<String> = [
        "com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.canary",
        "com.brave.Browser", "com.microsoft.edgemac", "company.thebrowser.Browser",
        "com.vivaldi.Vivaldi", "org.chromium.Chromium", "com.operasoftware.Opera",
    ]
    static let documentApps: Set<String> = [
        "com.apple.TextEdit", "com.apple.Preview", "com.apple.iWork.Pages",
        "com.apple.iWork.Numbers", "com.apple.iWork.Keynote", "com.barebones.bbedit",
        "com.apple.dt.Xcode", "com.microsoft.Word", "com.microsoft.Excel", "com.microsoft.Powerpoint",
    ]

    enum Kind { case web, mail, finder, document }

    static func kind(for bid: String) -> Kind? {
        switch bid {
        case "com.apple.Safari", "com.apple.SafariTechnologyPreview": return .web
        case _ where chromium.contains(bid): return .web
        case "com.apple.mail": return .mail
        case "com.apple.finder": return .finder
        case _ where documentApps.contains(bid): return .document
        default: return nil
        }
    }

    static func isSupported(_ app: NSRunningApplication?) -> Bool {
        guard let bid = app?.bundleIdentifier else { return false }
        return kind(for: bid) != nil
    }

    private static func script(for bid: String, kind: Kind) -> String {
        let tell = "tell application id \"\(bid)\""
        switch kind {
        case .web:
            if bid.hasPrefix("com.apple.Safari") {
                return "\(tell) to return (name of current tab of front window) & linefeed & (URL of current tab of front window)"
            }
            return "\(tell) to return (title of active tab of front window) & linefeed & (URL of active tab of front window)"
        case .mail:
            return """
            \(tell)
                set s to selection
                if s is {} then return ""
                set m to item 1 of s
                return (subject of m) & linefeed & "message://%3C" & (message id of m) & "%3E"
            end tell
            """
        case .finder:
            return """
            \(tell)
                set s to selection as alias list
                if s is {} then
                    try
                        return "" & linefeed & POSIX path of ((target of front window) as alias)
                    on error
                        return ""
                    end try
                end if
                return "" & linefeed & POSIX path of (item 1 of s)
            end tell
            """
        case .document:
            return "\(tell) to return (name of front document) & linefeed & \"file://\" & (path of front document)"
        }
    }

    static func capture(app: NSRunningApplication, completion: @escaping @MainActor (AutofillContext?) -> Void) {
        guard let bid = app.bundleIdentifier, let kind = kind(for: bid) else {
            Task { @MainActor in completion(nil) }
            return
        }
        let name = app.localizedName ?? ""
        let icon = app.icon
        let source = script(for: bid, kind: kind)

        DispatchQueue.global(qos: .userInitiated).async {
            let out = runOSA(source)
            var ctx: AutofillContext?
            if let out, !out.isEmpty {
                let lines = out.components(separatedBy: "\n")
                var title = lines.first?.trimmingCharacters(in: .whitespaces) ?? ""
                let rest = lines.dropFirst().joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                var url: URL?
                switch kind {
                case .finder:
                    if !rest.isEmpty {
                        let fileURL = URL(fileURLWithPath: rest)
                        url = fileURL
                        title = FileManager.default.displayName(atPath: fileURL.path)
                    }
                case .document:
                    let path = rest.replacingOccurrences(of: "file://", with: "")
                    if !path.isEmpty && path != "missing value" { url = URL(fileURLWithPath: path) }
                default:
                    url = URL(string: rest)
                }
                if !title.isEmpty || url != nil {
                    ctx = AutofillContext(title: title, url: url, appName: name, icon: icon)
                }
            }
            Task { @MainActor in completion(ctx) }
        }
    }

    private static func runOSA(_ source: String) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", source]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return nil }
        // Lascia tempo all'eventuale richiesta di permesso di macOS
        DispatchQueue.global().asyncAfter(deadline: .now() + 45) {
            if p.isRunning { p.terminate() }
        }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { return nil }
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
