import AppKit
import Network
import WidgetKit

/// "Active" always means that the firewall really blocks incoming connections, whoever changed it.
@MainActor
final class TravelMode: ObservableObject {
    /// Everything that touches the Mac, so that the tests can replace it.
    struct System {
        var readFirewall: () -> Firewall.State? = Firewall.read
        var runAsAdmin: @MainActor (_ command: String, _ prompt: String) -> Firewall.AdminResult = { Firewall.runAsAdmin($0, prompt: $1) }
        var stopSupabase: () -> Check = { Supabase().stopAll() }
        var openVPN: @MainActor () async -> String? = { await VPNApp().open() }
        var fullReport: (_ supabase: Check?) -> [Check] = { Audit.all(supabase: $0) }
        var liveReport: (_ firewall: Firewall.State?) -> [Check] = { Audit.live($0) }
        var readState: () -> Protection = SharedState.read
        var writeState: (Protection) throws -> Void = SharedState.write
        var reloadControl: () -> Void = { ControlCenter.shared.reloadControls(ofKind: SharedState.controlKind) }
        var showWindow: @MainActor () -> Void = { (NSApp.delegate as? AppDelegate)?.showWindow() }
        var expectsVPN: () -> Bool = { VPNApp().selected != nil }
        var authorizeAlerts: () async -> Bool = { await Notifier.shared.authorize() }
        var showAlert: (_ title: String, _ body: String) -> Void = { Notifier.shared.show(title: $0, body: $1) }
        var clearAlert: () -> Void = { Notifier.shared.clear() }
        var now: () -> Date = Date.init
        var after: @MainActor (_ seconds: TimeInterval, _ action: @escaping @MainActor () async -> Void) -> Void = { seconds, action in
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(seconds))
                await action()
            }
        }
        var defaults = UserDefaults.standard
    }

    static let shared = TravelMode()

    @Published private(set) var active = false
    @Published private(set) var busy: String?
    @Published private(set) var message: String?
    @Published private(set) var checks: [Check] = []
    @Published private(set) var reportDate: Date?
    /// macOS refuses the notifications: the window must say so, or their silence would look reassuring.
    @Published private(set) var alertsRefused = false

    private let system: System
    private var timer: Timer?
    private var changing = false
    /// Counts the changes made to the firewall. A check that started before the last one describes the past.
    private var changes = 0
    private var readable = false
    private var vpnAlert = VPNAlert()
    private var rechecking = false
    private let network = NWPathMonitor()
    private var networkChange: Task<Void, Never>?
    /// Keeps macOS from slowing the 10 s check down while the window is closed.
    private var activity: NSObjectProtocol?

    init(system: System? = nil) { self.system = system ?? System() }

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { _ in
            Task { @MainActor in await TravelMode.shared.poll() }
        }
        // A VPN that drops changes the network path: no need to wait for the timer.
        network.pathUpdateHandler = { _ in Task { @MainActor in TravelMode.shared.networkChanged() } }
        network.start(queue: .global(qos: .utility))
        Task { await refresh() }
    }

    /// One change comes as a burst of events: only the last one is worth a check.
    private func networkChanged() {
        networkChange?.cancel()
        networkChange = Task {
            try? await Task.sleep(for: .milliseconds(500))
            if !Task.isCancelled { await poll() }
        }
    }

    func set(_ on: Bool) async {
        // Only another change blocks this one: a click that launches the app arrives during the startup report.
        guard !changing else { return }
        changing = true
        system.showWindow()
        busy = tr("Pare-feu : macOS attend ton accord…", "Firewall: macOS is waiting for your approval…")
        message = nil
        defer { busy = nil; changing = false }

        let before = await background(system.readFirewall)
        if before?.blocksAll != on {
            if on, let before { save(before) }
            let previous = savedState()
            let result = system.runAsAdmin(on ? Firewall.protectCommand : Firewall.restoreCommand(previous),
                                           on ? tr("ProtectGo veut activer le pare-feu.", "ProtectGo wants to turn on the firewall.") : Firewall.restorePrompt(previous))
            changes += 1
            switch result {
            case .done: break
            case .cancelled: message = tr("Annulé : rien n'a été modifié.", "Cancelled: nothing was changed.")
            case .failed(let reason): message = tr("Le pare-feu n'a pas pu être modifié : \(reason)", "The firewall could not be changed: \(reason)")
            }
        }
        // Always read again: the firewall may have changed since the last check.
        await poll()
        guard readable, active == on else {
            message = message ?? (readable ? tr("macOS n'a pas appliqué le réglage du pare-feu.", "macOS did not apply the firewall setting.") : tr("L'état du pare-feu est illisible.", "The state of the firewall is unreadable."))
            return
        }

        var supabase: Check?
        if on {
            authorizeAlerts()
            busy = tr("Arrêt des Supabase locaux…", "Stopping local Supabase stacks…")
            supabase = await background(system.stopSupabase)
            await openVPN()
        }
        busy = tr("Bilan en cours…", "Checking…")
        await report(supabase)
    }

    /// Protection stays on when the VPN app does not open: only the user can fix that.
    func openVPN() async { message = await system.openVPN() }

    func refresh() async {
        guard busy == nil else { return }
        busy = tr("Bilan en cours…", "Checking…")
        message = nil
        await poll()
        recheckAlerts()
        await report(nil, unlessChanging: true)
        // A change that started meanwhile owns the display from now on.
        if !changing { busy = nil }
    }

    private func report(_ supabase: Check?, unlessChanging: Bool = false) async {
        let build = system.fullReport, started = changes
        let result = await background { build(supabase) }
        if started != changes || unlessChanging && changing { return }
        checks = result
        reportDate = Date()
    }

    /// Fast checks, so that neither the window nor the control keeps a reassuring state that is over.
    func poll() async {
        let read = system.readFirewall, live = system.liveReport, started = changes
        let (state, fresh) = await background { () -> (Firewall.State?, [Check]) in
            let state = read()
            return (state, live(state))
        }
        // Too late: its result would hide the new state and erase the settings saved to be restored.
        guard started == changes else { return }
        let before = active
        readable = state != nil
        active = state?.blocksAll == true
        for check in fresh {
            if let index = checks.firstIndex(where: { $0.title == check.title }) { checks[index] = check }
        }
        if let vpn = fresh.first(where: { $0.title == "VPN" }) {
            switch vpnAlert.update(vpn, active: active, expected: system.expectsVPN(), now: system.now()) {
            case .none: break
            case .notify(let title): system.showAlert(title, vpn.detail)
            case .clear: system.clearAlert()
            }
            if vpnAlert.needsRecheck, !rechecking {
                rechecking = true
                system.after(VPNAlert.timeToRecover + 0.5) { [weak self] in
                    self?.rechecking = false
                    await self?.poll()
                }
            }
        }
        // Settings saved before an activation that is over must not be restored later. One failed read proves nothing.
        if let state, !state.blocksAll { forgetSaved() }
        if active, activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Watching the firewall")
        } else if !active, let current = activity {
            ProcessInfo.processInfo.endActivity(current)
            activity = nil
        }
        publish(reload: before != active || changing)
    }

    /// The permission can change in System Settings at any time.
    func recheckAlerts() { if active { authorizeAlerts() } }

    /// Not awaited: macOS may be waiting for the user's answer, and protection must not wait for it.
    private func authorizeAlerts() {
        let authorize = system.authorizeAlerts
        Task { alertsRefused = !(await authorize()) }
    }

    /// Once the app has quit nobody watches the firewall, so the control must stop claiming protection.
    func willQuit() {
        guard active else { return }
        system.clearAlert()
        try? system.writeState(.unverified)
        system.reloadControl()
    }

    /// Writes on every check: the age of the file proves that the state is still being watched.
    private func publish(reload: Bool) {
        let before = system.readState()
        let state: Protection = !readable ? .unverified : active ? .protected : .off
        do { try system.writeState(state) } catch { message = tr("État non transmis au centre de contrôle.", "The state was not sent to Control Center.") }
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
