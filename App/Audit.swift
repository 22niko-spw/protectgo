import Foundation

struct Check: Identifiable {
    enum Level { case ok, warning, danger }
    let level: Level
    let title: String
    let detail: String
    /// What the user can do about it. Only for problems.
    let fix: String?
    /// The page of System Settings where it is done.
    let settings: Settings?
    var id: String { title }
    init(_ level: Level, _ title: String, _ detail: String, fix: String? = nil, settings: Settings? = nil) {
        self.level = level
        self.title = title
        self.detail = detail
        self.fix = fix
        self.settings = settings
    }

    enum Settings: String {
        case fileVault = "com.apple.settings.PrivacySecurity.extension?FileVault"
        case lockScreen = "com.apple.Lock-Screen-Settings.extension"
        var url: URL { URL(string: "x-apple.systempreferences:" + rawValue)! }
    }
}

/// Read-only checks: nothing here changes the Mac.
enum Audit {
    static func all(supabase: Check? = nil) -> [Check] {
        let live = live(Firewall.read()), slow = slow(supabase: supabase)
        return [live[0], live[1], live[2], slow[0], live[3]] + slow.dropFirst()
    }

    /// Fast checks, repeated every 10 s: firewall, VPN, Wi-Fi, ports.
    static func live(_ firewall: Firewall.State?) -> [Check] {
        let vpn = vpn()
        return [firewallCheck(firewall), vpn, WiFi.check(WiFi.read(), vpn: vpn.level == .ok), ports(blocked: firewall?.blocksAll == true)]
    }

    private static func slow(supabase: Check?) -> [Check] {
        [supabase ?? Supabase().check(), fileVault(), screenLock(), backups()]
    }

    static func firewallCheck(_ state: Firewall.State?) -> Check {
        guard let state else { return Check(.danger, tr("Pare-feu", "Firewall"), tr("État illisible", "Unreadable state")) }
        switch state.level {
        case 2: return Check(.ok, tr("Pare-feu", "Firewall"), tr("Bloque les connexions entrantes non essentielles", "Blocks non-essential incoming connections") + (state.stealth ? tr(", mode furtif", ", stealth mode") : ""))
        case 1: return Check(.warning, tr("Pare-feu", "Firewall"), tr("Activé, mais accepte les apps autorisées", "On, but accepts allowed apps"), fix: tr("Clique sur Activer pour tout bloquer.", "Click Turn On to block everything."))
        default: return Check(.danger, tr("Pare-feu", "Firewall"), tr("Désactivé", "Off"), fix: tr("Clique sur Activer.", "Click Turn On."))
        }
    }

    static func vpn() -> Check {
        // Ask for public addresses: a full-tunnel VPN can leave the default route untouched.
        vpnCheck(ipv4: run("/sbin/route", ["-n", "get", "1.1.1.1"]).output,
                 ipv6: run("/sbin/route", ["-n", "get", "-inet6", "2606:4700:4700::1111"], includeErrors: true).output,
                 table: run("/usr/sbin/netstat", ["-rn", "-f", "inet"]).output,
                 table6: run("/usr/sbin/netstat", ["-rn", "-f", "inet6"]).output,
                 // Never "connect in Spotify": an app that does not look like a VPN is not named.
                 app: VPNApp().selected.flatMap { VPNApp.looksLikeVPN($0) ? VPNApp.name($0) : nil })
    }

    static var offline: String { tr("Pas de connexion internet", "No internet connection") }

    static func vpnCheck(ipv4: String, ipv6: String, table: String, table6: String, app: String? = nil) -> Check {
        func interface(_ route: String) -> Substring? { route.firstMatch(of: /interface: (\S+)/)?.1 }
        guard let v4 = interface(ipv4) else { return Check(.warning, "VPN", offline, fix: tr("Rejoins le wifi et valide sa page d'accueil.", "Join the Wi-Fi network and complete its login page.")) }
        guard Routes.isTunnel(v4) else { return Check(.warning, "VPN", tr("Non connecté : ", "Not connected: ") + (app.map { tr("connecte-toi dans \($0)", "connect in \($0)") } ?? tr("connecte ton VPN", "connect your VPN"))) }
        if let v6 = interface(ipv6), !Routes.isTunnel(v6), v6 != "lo0" {
            return Check(.warning, "VPN", tr("Connecté, mais le trafic IPv6 passe à côté", "Connected, but IPv6 traffic goes around it"),
                         fix: tr("Active la protection IPv6 de ton VPN, ou change de réseau.", "Turn on your VPN's IPv6 protection, or change network."))
        }
        // Only an explicit answer means that there is no IPv6: a failed command proves nothing.
        let ipv6Known = interface(ipv6) != nil || ipv6.contains("not in table") || ipv6.contains("unreachable")
        guard ipv6Known, let outside4 = Routes.outsideVPN(table), let outside6 = Routes.outsideVPN6(table6) else {
            return Check(.warning, "VPN", tr("Connecté, mais les routes sont impossibles à vérifier", "Connected, but the routes cannot be checked"), fix: tr("Reconnecte ton VPN.", "Reconnect your VPN."))
        }
        let outside = outside4 + outside6
        if !outside.isEmpty {
            let list = outside.prefix(5).joined(separator: ", ")
            return Check(.danger, "VPN", tr("Ce réseau détourne du trafic hors du VPN : \(list). Change de réseau.", "This network diverts traffic out of the VPN: \(list). Change network."))
        }
        return Check(.ok, "VPN", tr("Le trafic passe par un VPN", "Traffic goes through a VPN"))
    }

    static func parsePorts(_ lsof: String) -> [String] {
        let entries = lsof.split(separator: "\n").dropFirst().compactMap { line -> String? in
            let fields = line.split(separator: " ", omittingEmptySubsequences: true)
            guard fields.count >= 9 else { return nil }
            let address = fields[8]
            if address.hasPrefix("127.") || address.hasPrefix("[::1]") { return nil }
            return "\(fields[0]) (\(address.split(separator: ":").last ?? ""))"
        }
        return Array(Set(entries)).sorted()
    }

    static func ports(blocked: Bool) -> Check {
        portsCheck(run("/usr/sbin/lsof", ["-nP", "-iTCP", "-sTCP:LISTEN"]).output, services: SystemServices.open(), blocked: blocked)
    }

    static func portsCheck(_ lsof: String, services: [String]?, blocked: Bool) -> Check {
        guard lsof.contains("COMMAND"), let services else { return Check(.warning, tr("Ports TCP", "TCP ports"), tr("Impossible à vérifier", "Cannot be checked")) }
        let open = parsePorts(lsof) + services
        if open.isEmpty { return Check(.ok, tr("Ports TCP", "TCP ports"), tr("Aucun service connu n'est ouvert", "No known service is open")) }
        let list = open.joined(separator: ", ")
        guard blocked else { return Check(.warning, tr("Ports TCP", "TCP ports"), tr("Visibles depuis le réseau : \(list)", "Visible from the network: \(list)"), fix: tr("Clique sur Activer pour les filtrer.", "Click Turn On to filter them.")) }
        return open.contains { $0.hasPrefix("com.docke") }
            ? Check(.warning, tr("Ports TCP", "TCP ports"), tr("Docker expose des ports, filtrés par le pare-feu. Arrête-le si tu ne t'en sers pas : \(list)", "Docker exposes ports, filtered by the firewall. Quit it if you are not using it: \(list)"))
            : Check(.ok, tr("Ports TCP", "TCP ports"), tr("Filtrés par le pare-feu : \(list)", "Filtered by the firewall: \(list)"))
    }

    static func fileVault() -> Check { fileVaultCheck(run("/usr/bin/fdesetup", ["status"]).output) }

    static func fileVaultCheck(_ output: String) -> Check {
        // "FileVault is On" is also printed while the disk is still being encrypted, or already being decrypted.
        if output.contains("Decryption in progress") {
            return Check(.danger, tr("Disque", "Disk"), tr("Déchiffrement en cours", "Being decrypted"), fix: tr("Réactive FileVault une fois le déchiffrement terminé.", "Turn FileVault back on once decryption is finished."), settings: .fileVault)
        }
        if output.contains("Encryption in progress") || output.contains("FileVault is On, but") {
            return Check(.warning, tr("Disque", "Disk"), tr("Chiffrement pas encore terminé", "Encryption not finished yet"), fix: tr("Laisse le Mac branché jusqu'à la fin, et redémarre-le si macOS le demande.", "Keep the Mac plugged in until it is done, and restart it if macOS asks."), settings: .fileVault)
        }
        return output.contains("FileVault is On")
            ? Check(.ok, tr("Disque", "Disk"), tr("Chiffré par FileVault", "Encrypted by FileVault"))
            : Check(.danger, tr("Disque", "Disk"), tr("FileVault non confirmé", "FileVault not confirmed"), fix: tr("Active FileVault et garde bien la clé de secours.", "Turn on FileVault and keep the recovery key safe."), settings: .fileVault)
    }

    private static var lockFix: String { tr("Demande le mot de passe immédiatement après la veille.", "Require the password immediately after sleep.") }

    static func lockCheck(_ output: String) -> Check {
        if output.contains("immediate") { return Check(.ok, tr("Verrouillage", "Lock"), tr("Immédiat", "Immediate")) }
        if let match = output.firstMatch(of: /delay is (\d+) seconds/), let seconds = Int(match.1) {
            let text = seconds < 60 ? "\(seconds) s" : "\(seconds / 60) min"
            let detail = tr("Mot de passe demandé \(text) après la veille", "Password required \(text) after sleep")
            return seconds <= 60 ? Check(.ok, tr("Verrouillage", "Lock"), detail)
                : Check(.warning, tr("Verrouillage", "Lock"), detail, fix: lockFix, settings: .lockScreen)
        }
        return Check(.warning, tr("Verrouillage", "Lock"), tr("Mot de passe après la veille non confirmé", "Password after sleep not confirmed"), fix: lockFix, settings: .lockScreen)
    }

    static func screenLock() -> Check { lockCheck(run("/usr/sbin/sysadminctl", ["-screenLock", "status"], includeErrors: true).output) }

    /// Reading a repository must not run what its config asks for: fsmonitor, hooks and submodules are turned off here.
    private static func git(_ path: String, _ args: [String]) -> CommandResult {
        run("/usr/bin/git", ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-C", path] + args, timeout: 20)
    }

    /// Content filters cannot be turned off, so "git status" is skipped when the repository defines its own.
    private static func definesFilters(_ path: String) -> Bool {
        let result = git(path, ["config", "--show-scope", "--includes", "--get-regexp", #"^filter\..*\.(clean|process)$"#])
        if result.status == 1 { return false }
        guard result.ok else { return true }
        return result.output.split(separator: "\n").contains { !$0.hasPrefix("system") && !$0.hasPrefix("global") }
    }

    /// nil when everything is committed and pushed.
    static func backupIssue(_ path: String) -> String? {
        guard FileManager.default.fileExists(atPath: path + "/.git") else { return tr("sans git", "no git") }
        let remotes = git(path, ["remote"])
        guard remotes.ok else { return tr("illisible", "unreadable") }
        if remotes.output.isEmpty { return tr("aucun dépôt distant", "no remote") }
        if definesFilters(path) { return tr("filtres git personnalisés, non vérifié", "custom git filters, not checked") }
        // Branches, plus commits made on no branch. An empty repository has no HEAD.
        let head = git(path, ["rev-parse", "-q", "--verify", "HEAD"]).ok ? ["HEAD"] : []
        let status = git(path, ["status", "--porcelain", "--ignore-submodules=all", "--untracked-files=normal"])
        let unpushed = git(path, ["rev-list", "--count", "--branches"] + head + ["--not", "--remotes"])
        let files = git(path, ["ls-files", "-v"])
        guard status.ok, unpushed.ok, files.ok, let stashes = localStashes(path),
              let ahead = Int(unpushed.output.trimmingCharacters(in: .whitespacesAndNewlines))
        else { return tr("illisible", "unreadable") }
        let dirty = status.output.split(separator: "\n").count
        // A lowercase tag marks a file whose changes git was told to hide (assume-unchanged).
        let hidden = files.output.split(separator: "\n").filter { $0.first?.isLowercase == true }.count
        var notes: [String] = []
        if dirty > 0 { notes.append(tr("\(dirty) non commité\(dirty > 1 ? "s" : "")", "\(dirty) uncommitted")) }
        if ahead > 0 { notes.append(tr("\(ahead) commit\(ahead > 1 ? "s" : "") non poussé\(ahead > 1 ? "s" : "")", "\(ahead) unpushed commit\(ahead > 1 ? "s" : "")")) }
        if stashes > 0 { notes.append(tr("\(stashes) stash non sauvegardé\(stashes > 1 ? "s" : "")", "\(stashes) unsaved stash\(stashes > 1 ? "es" : "")")) }
        if hidden > 0 { notes.append(tr("\(hidden) fichier\(hidden > 1 ? "s" : "") masqué\(hidden > 1 ? "s" : "") à git", "\(hidden) file\(hidden > 1 ? "s" : "") hidden from git")) }
        return notes.isEmpty ? nil : notes.joined(separator: ", ")
    }

    /// Stashes whose content is not already on a remote branch. nil when unreadable.
    private static func localStashes(_ path: String) -> Int? {
        guard git(path, ["rev-parse", "-q", "--verify", "refs/stash"]).ok else { return 0 }
        let entries = git(path, ["rev-list", "--walk-reflogs", "refs/stash"])
        guard entries.ok else { return nil }
        var count = 0
        for entry in entries.output.split(separator: "\n") {
            let missing = git(path, ["rev-list", "--max-count=1", String(entry), "--not", "--remotes"])
            guard missing.ok else { return nil }
            if !missing.output.isEmpty { count += 1 }
        }
        return count
    }

    static func backups(root: URL = ProjectsFolder().url) -> Check {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: root.path) else {
            return Check(.warning, tr("Sauvegarde", "Backup"), tr("Impossible de lire \(ProjectsFolder.display(root)) : choisis ton dossier de projets avec l'engrenage", "Cannot read \(ProjectsFolder.display(root)): choose your projects folder with the gear"))
        }
        // The chosen folder may be a single project instead of a folder of projects.
        if names.contains(".git") {
            return backupIssue(root.path).map { Check(.warning, tr("Sauvegarde", "Backup"), "\(root.lastPathComponent) (\($0))") }
                ?? Check(.ok, tr("Sauvegarde", "Backup"), tr("\(root.lastPathComponent) est poussé", "\(root.lastPathComponent) is pushed"))
        }
        let projects = names.sorted().filter { name in
            var isDirectory: ObjCBool = false
            return !name.hasPrefix(".") && FileManager.default.fileExists(atPath: root.appendingPathComponent(name).path, isDirectory: &isDirectory)
                && isDirectory.boolValue
        }
        // Nothing was checked: that must not look like a good result.
        if projects.isEmpty { return Check(.warning, tr("Sauvegarde", "Backup"), tr("Aucun projet dans \(ProjectsFolder.display(root))", "No project in \(ProjectsFolder.display(root))")) }
        // Four at a time: git spends most of its time waiting, and the Mac must stay responsive.
        let workers = 4, lock = NSLock()
        var issues = [String?](repeating: nil, count: projects.count)
        DispatchQueue.concurrentPerform(iterations: workers) { worker in
            for index in stride(from: worker, to: projects.count, by: workers) {
                let issue = backupIssue(root.appendingPathComponent(projects[index]).path)
                lock.withLock { issues[index] = issue }
            }
        }
        let risky = zip(projects, issues).compactMap { name, issue in issue.map { "\(name) (\($0))" } }
        return risky.isEmpty ? Check(.ok, tr("Sauvegarde", "Backup"), tr("Tous les projets sont poussés", "All projects are pushed"))
                             : Check(.warning, tr("Sauvegarde", "Backup"), risky.joined(separator: "\n"))
    }
}
