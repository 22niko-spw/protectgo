import AppKit
import WidgetKit

/// "Active" always means that the firewall really blocks everything, whoever changed it.
@MainActor
final class TravelMode: ObservableObject {
    static let shared = TravelMode()

    @Published private(set) var active = false
    @Published private(set) var busy: String?
    @Published private(set) var message: String?
    @Published private(set) var checks: [Check] = []

    private var timer: Timer?
    private let defaults = UserDefaults.standard

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { _ in
            Task { @MainActor in await TravelMode.shared.poll() }
        }
        Task { await refresh() }
    }

    func set(_ on: Bool) async {
        guard busy == nil else { return }
        (NSApp.delegate as? AppDelegate)?.showWindow()
        busy = "Pare-feu : macOS attend ton mot de passe…"
        message = nil
        defer { busy = nil }

        let before = await background { Firewall.read() }
        if before?.blocksAll != on {
            if on, let before { save(before) }
            let result = Firewall.runAsAdmin(
                on ? Firewall.protectCommand : Firewall.restoreCommand(savedState()),
                prompt: on ? "Mode voyage veut activer le pare-feu." : "Mode voyage veut remettre le pare-feu comme avant.")
            switch result {
            case .done: break
            case .cancelled: message = "Annulé : rien n'a été modifié."
            case .failed(let reason): message = "Le pare-feu n'a pas pu être modifié : \(reason)"
            }
            await poll()
            guard active == on else {
                message = message ?? "macOS n'a pas appliqué le réglage du pare-feu."
                publish(force: true)
                return
            }
        }

        var supabase: Check?
        if on {
            busy = "Arrêt des Supabase locaux…"
            supabase = await background { Supabase.stopAll() }
            let nord = URL(fileURLWithPath: "/Applications/NordVPN.app")
            let config = NSWorkspace.OpenConfiguration()
            config.activates = false
            _ = try? await NSWorkspace.shared.openApplication(at: nord, configuration: config)
        }
        busy = "Bilan en cours…"
        let result = supabase
        checks = await background { Audit.all(supabase: result) }
        publish(force: true)
    }

    func refresh() async {
        guard busy == nil else { return }
        busy = "Bilan en cours…"
        await poll()
        checks = await background { Audit.all() }
        busy = nil
        publish(force: true)
    }

    /// Cheap check, so that the control follows a change made in System Settings.
    func poll() async {
        let state = await background { Firewall.read() }
        let now = state?.blocksAll == true
        let changed = now != active
        active = now
        if changed {
            if let index = checks.firstIndex(where: { $0.title == "Pare-feu" }) { checks[index] = Audit.firewallCheck(state) }
            publish(force: false)
        }
    }

    private func publish(force: Bool) {
        guard force || SharedState.read() != active else { return }
        do { try SharedState.write(active) } catch { message = "État non transmis au centre de contrôle." }
        ControlCenter.shared.reloadControls(ofKind: SharedState.controlKind)
    }

    private func save(_ state: Firewall.State) {
        defaults.set(state.level, forKey: "previousLevel")
        defaults.set(state.stealth, forKey: "previousStealth")
    }

    private func savedState() -> Firewall.State? {
        guard defaults.object(forKey: "previousLevel") != nil else { return nil }
        return Firewall.State(level: defaults.integer(forKey: "previousLevel"), stealth: defaults.bool(forKey: "previousStealth"))
    }

    private func background<T>(_ work: @escaping () -> T) async -> T {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async { continuation.resume(returning: work()) }
        }
    }
}
