import AppKit
import WidgetKit

/// "Active" always means that the firewall really blocks incoming connections, whoever changed it.
@MainActor
final class TravelMode: ObservableObject {
    /// Everything that touches the Mac, so that the tests can replace it.
    struct System {
        var readFirewall: () -> Firewall.State? = Firewall.read
        var runAsAdmin: @MainActor (_ command: String, _ prompt: String) -> Firewall.AdminResult = { Firewall.runAsAdmin($0, prompt: $1) }
        var stopSupabase: () -> Check = { Supabase().stopAll() }
        var openVPN: @MainActor () async -> Void = {
            guard let app = VPNApp().selected else { return }
            let config = NSWorkspace.OpenConfiguration()
            config.activates = false
            _ = try? await NSWorkspace.shared.openApplication(at: app, configuration: config)
        }
        var fullReport: (_ supabase: Check?) -> [Check] = { Audit.all(supabase: $0) }
        var liveReport: (_ firewall: Firewall.State?) -> [Check] = { Audit.live($0) }
        var readState: () -> Protection = SharedState.read
        var writeState: (Protection) throws -> Void = SharedState.write
        var reloadControl: () -> Void = { ControlCenter.shared.reloadControls(ofKind: SharedState.controlKind) }
        var showWindow: @MainActor () -> Void = { (NSApp.delegate as? AppDelegate)?.showWindow() }
        var defaults = UserDefaults.standard
    }

    static let shared = TravelMode()

    @Published private(set) var active = false
    @Published private(set) var busy: String?
    @Published private(set) var message: String?
    @Published private(set) var checks: [Check] = []
    @Published private(set) var reportDate: Date?

    private let system: System
    private var timer: Timer?
    private var changing = false
    private var readable = false
    /// Keeps macOS from slowing the 10 s check down while the window is closed.
    private var activity: NSObjectProtocol?

    init(system: System? = nil) { self.system = system ?? System() }

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { _ in
            Task { @MainActor in await TravelMode.shared.poll() }
        }
        Task { await refresh() }
    }

    func set(_ on: Bool) async {
        // Only another change blocks this one: a click that launches the app arrives during the startup report.
        guard !changing else { return }
        changing = true
        system.showWindow()
        busy = "Pare-feu : macOS attend ton mot de passe…"
        message = nil
        defer { busy = nil; changing = false }

        let before = await background(system.readFirewall)
        if before?.blocksAll != on {
            if on, let before { save(before) }
            let previous = savedState()
            let result = system.runAsAdmin(on ? Firewall.protectCommand : Firewall.restoreCommand(previous),
                                           on ? "ProtectGo veut activer le pare-feu." : Firewall.restorePrompt(previous))
            switch result {
            case .done: break
            case .cancelled: message = "Annulé : rien n'a été modifié."
            case .failed(let reason): message = "Le pare-feu n'a pas pu être modifié : \(reason)"
            }
        }
        // Always read again: the firewall may have changed since the last check.
        await poll()
        guard readable, active == on else {
            message = message ?? (readable ? "macOS n'a pas appliqué le réglage du pare-feu." : "L'état du pare-feu est illisible.")
            return
        }

        var supabase: Check?
        if on {
            busy = "Arrêt des Supabase locaux…"
            supabase = await background(system.stopSupabase)
            await system.openVPN()
        }
        busy = "Bilan en cours…"
        await report(supabase)
    }

    func refresh() async {
        guard busy == nil else { return }
        busy = "Bilan en cours…"
        message = nil
        await poll()
        await report(nil, unlessChanging: true)
        // A change that started meanwhile owns the display from now on.
        if !changing { busy = nil }
    }

    private func report(_ supabase: Check?, unlessChanging: Bool = false) async {
        let build = system.fullReport
        let result = await background { build(supabase) }
        if unlessChanging, changing { return }
        checks = result
        reportDate = Date()
    }

    /// Fast checks, so that neither the window nor the control keeps a reassuring state that is over.
    func poll() async {
        let read = system.readFirewall, live = system.liveReport
        let (state, fresh) = await background { () -> (Firewall.State?, [Check]) in
            let state = read()
            return (state, live(state))
        }
        let before = active
        readable = state != nil
        active = state?.blocksAll == true
        for check in fresh {
            if let index = checks.firstIndex(where: { $0.title == check.title }) { checks[index] = check }
        }
        // Settings saved before an activation that is over must not be restored later. One failed read proves nothing.
        if let state, !state.blocksAll { forgetSaved() }
        if active, activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Surveillance du pare-feu")
        } else if !active, let current = activity {
            ProcessInfo.processInfo.endActivity(current)
            activity = nil
        }
        publish(reload: before != active || changing)
    }

    /// Once the app has quit nobody watches the firewall, so the control must stop claiming protection.
    func willQuit() {
        guard active else { return }
        try? system.writeState(.unverified)
        system.reloadControl()
    }

    /// Writes on every check: the age of the file proves that the state is still being watched.
    private func publish(reload: Bool) {
        let before = system.readState()
        let state: Protection = !readable ? .unverified : active ? .protected : .off
        do { try system.writeState(state) } catch { message = "État non transmis au centre de contrôle." }
        if reload || before != state { system.reloadControl() }
    }

    private func forgetSaved() {
        system.defaults.removeObject(forKey: "previousLevel")
        system.defaults.removeObject(forKey: "previousStealth")
    }

    private func save(_ state: Firewall.State) {
        system.defaults.set(state.level, forKey: "previousLevel")
        system.defaults.set(state.stealth, forKey: "previousStealth")
    }

    private func savedState() -> Firewall.State? {
        guard system.defaults.object(forKey: "previousLevel") != nil else { return nil }
        return Firewall.State(level: system.defaults.integer(forKey: "previousLevel"),
                              stealth: system.defaults.bool(forKey: "previousStealth"))
    }

    private func background<T>(_ work: @escaping () -> T) async -> T {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async { continuation.resume(returning: work()) }
        }
    }
}
