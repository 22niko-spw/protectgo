import AppKit
import Security
import UniformTypeIdentifiers

/// The VPN app opened on activation. The report never relies on it: it checks where traffic really goes.
/// Read again on every use, so that a new choice applies without restarting.
struct VPNApp {
    /// Missing = never asked, empty = no VPN, otherwise the path of the app.
    private static let key = "vpnApp"

    var defaults = UserDefaults.standard
    var exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }

    var launch: @MainActor (URL) async throws -> Void = { app in
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        _ = try await NSWorkspace.shared.openApplication(at: app, configuration: config)
    }

    private var path: String? { defaults.string(forKey: Self.key) }

    /// False on first launch, and when the chosen app has been removed: the user is asked (again).
    var isConfigured: Bool { path.map { $0.isEmpty || exists(URL(fileURLWithPath: $0)) } ?? false }

    var selected: URL? {
        guard let path, !path.isEmpty else { return nil }
        let url = URL(fileURLWithPath: path)
        return exists(url) ? url : nil
    }

    var name: String? { selected.map(Self.name) }

    static func name(_ url: URL) -> String { url.deletingPathExtension().lastPathComponent }

    /// A hint, never proof: some real VPNs declare nothing to macOS, and some other apps do.
    static func looksLikeVPN(_ app: URL) -> Bool {
        if name(app).localizedCaseInsensitiveContains("vpn") { return true }
        let nested = ["Contents/PlugIns", "Contents/Library/SystemExtensions"].flatMap {
            (try? FileManager.default.contentsOfDirectory(at: app.appendingPathComponent($0), includingPropertiesForKeys: nil)) ?? []
        }
        return ([app] + nested).contains(where: declaresNetworkExtension)
    }

    /// Reads the entitlements in the signature, without running the app.
    private static func declaresNetworkExtension(_ bundle: URL) -> Bool {
        var code: SecStaticCode?
        var info: CFDictionary?
        guard SecStaticCodeCreateWithPath(bundle as CFURL, [], &code) == errSecSuccess, let code,
              SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSRequirementInformation), &info) == errSecSuccess,
              let entitlements = (info as? [String: Any])?[kSecCodeInfoEntitlementsDict as String] as? [String: Any]
        else { return false }
        return ["networkextension", "vpn.api"].contains { entitlements["com.apple.developer.networking.\($0)"] != nil }
    }

    /// nil means "no VPN".
    func select(_ url: URL?) { defaults.set(url?.path ?? "", forKey: Self.key) }

    /// Opens the chosen app, and returns what to tell the user when that fails.
    @MainActor func open() async -> String? {
        guard let path, !path.isEmpty else { return nil }
        guard let app = selected else { return tr("L'app de ton VPN est introuvable : choisis-la avec l'engrenage.", "Your VPN app cannot be found: choose it with the gear.") }
        do {
            try await launch(app)
            return nil
        } catch {
            return tr("\(Self.name(app)) ne s'est pas ouvert : lance-le toi-même.", "\(Self.name(app)) did not open: open it yourself.")
        }
    }

    /// nil when the panel is cancelled.
    @MainActor static func pick() -> URL? {
        let panel = NSOpenPanel()
        panel.message = tr("Choisis l'app de ton VPN.", "Choose your VPN app.")
        panel.prompt = tr("Choisir", "Choose")
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        return panel.runModal() == .OK ? panel.url : nil
    }
}
