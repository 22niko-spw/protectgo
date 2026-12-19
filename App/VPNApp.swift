import AppKit
import UniformTypeIdentifiers

/// The VPN app opened on activation. The report never relies on it: it checks where traffic really goes.
struct VPNApp {
    static let fallback = URL(fileURLWithPath: "/Applications/NordVPN.app")
    private static let key = "vpnApp"

    var defaults = UserDefaults.standard
    var exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }

    /// nil when the user chose none, or when the app is not installed (any more).
    var selected: URL? {
        // An empty path means "none": without any choice yet, NordVPN is used if it is installed.
        guard let path = defaults.string(forKey: Self.key) else { return exists(Self.fallback) ? Self.fallback : nil }
        let url = URL(fileURLWithPath: path)
        return !path.isEmpty && exists(url) ? url : nil
    }

    var name: String? { selected?.deletingPathExtension().lastPathComponent }

    func select(_ url: URL?) { defaults.set(url?.path ?? "", forKey: Self.key) }

    /// Returns false when the panel is cancelled, which keeps the current choice.
    @MainActor func choose() -> Bool {
        let panel = NSOpenPanel()
        panel.message = "Choisis l'app de ton VPN. ProtectGo l'ouvrira à chaque activation."
        panel.prompt = "Choisir"
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        select(url)
        return true
    }
}
