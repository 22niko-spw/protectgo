import Foundation

enum Firewall {
    static let tool = "/usr/libexec/ApplicationFirewall/socketfilterfw"

    struct State: Equatable {
        /// 0 = off, 1 = on, 2 = blocking all incoming connections.
        let level: Int
        let stealth: Bool
        var blocksAll: Bool { level == 2 }
    }

    static func parse(global: String, stealth: String) -> State? {
        guard let match = global.firstMatch(of: /State = (\d)/), let level = Int(match.1) else { return nil }
        return State(level: level, stealth: stealth.contains("is on"))
    }

    /// nil when the state cannot be read: never guess that the Mac is protected.
    static func read() -> State? {
        parse(global: run(tool, ["--getglobalstate"]).output, stealth: run(tool, ["--getstealthmode"]).output)
    }

    static let protectCommand = command(["--setglobalstate on", "--setblockall on", "--setstealthmode on"])

    /// Restores the settings found before activation. Without them, only lifts "block all".
    static func restoreCommand(_ previous: State?) -> String {
        guard let previous else { return command(["--setblockall off"]) }
        return command([
            "--setblockall off",
            "--setstealthmode \(previous.stealth ? "on" : "off")",
            "--setglobalstate \(previous.level == 0 ? "off" : "on")",
        ])
    }

    /// Says what the password is for, so that turning the firewall off is never a surprise.
    static func restorePrompt(_ previous: State?) -> String {
        previous?.level == 0
            ? tr("ProtectGo va éteindre complètement le pare-feu, comme avant son activation.", "ProtectGo will turn the firewall off completely, as it was before.")
            : tr("ProtectGo va lever le blocage total. Le pare-feu restera activé.", "ProtectGo will stop blocking everything. The firewall will stay on.")
    }

    private static func command(_ flags: [String]) -> String {
        flags.map { "\(tool) \($0)" }.joined(separator: " && ")
    }

    enum AdminResult: Equatable { case done, cancelled, failed(String) }

    /// Shows the macOS password prompt. The app never sees the password.
    @MainActor
    static func runAsAdmin(_ command: String, prompt: String) -> AdminResult {
        let source = "do shell script \"\(command)\" with prompt \"\(prompt)\" with administrator privileges"
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        guard let error else { return .done }
        if error[NSAppleScript.errorNumber] as? Int == -128 { return .cancelled }
        return .failed(error[NSAppleScript.errorMessage] as? String ?? tr("Erreur inconnue", "Unknown error"))
    }
}
