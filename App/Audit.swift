import Foundation

struct Check: Identifiable {
    enum Level { case ok, warning, danger }
    let level: Level
    let title: String
    let detail: String
    var id: String { title }
    init(_ level: Level, _ title: String, _ detail: String) {
        self.level = level
        self.title = title
        self.detail = detail
    }
}

/// Read-only checks: nothing here changes the Mac.
enum Audit {
    static func all(supabase: Check? = nil) -> [Check] {
        let live = live(Firewall.read()), slow = slow(supabase: supabase)
        return [live[0], live[1], slow[0], live[2]] + slow.dropFirst()
    }

    /// Fast checks, repeated every 10 s: firewall, VPN, ports.
    static func live(_ firewall: Firewall.State?) -> [Check] {
        [firewallCheck(firewall), vpn(), ports(blocked: firewall?.blocksAll == true)]
    }

    private static func slow(supabase: Check?) -> [Check] {
        [supabase ?? Supabase().check(), fileVault(), screenLock(), backups()]
    }

    static func firewallCheck(_ state: Firewall.State?) -> Check {
        guard let state else { return Check(.danger, "Pare-feu", "État illisible") }
        switch state.level {
        case 2: return Check(.ok, "Pare-feu", "Bloque les connexions entrantes non essentielles" + (state.stealth ? ", mode furtif" : ""))
        case 1: return Check(.warning, "Pare-feu", "Activé, mais accepte les apps autorisées")
        default: return Check(.danger, "Pare-feu", "Désactivé")
        }
    }

    static func vpn() -> Check {
        // Ask for public addresses: a full-tunnel VPN can leave the default route untouched.
        vpnCheck(ipv4: run("/sbin/route", ["-n", "get", "1.1.1.1"]).output,
                 ipv6: run("/sbin/route", ["-n", "get", "-inet6", "2606:4700:4700::1111"]).output,
                 table: run("/usr/sbin/netstat", ["-rn", "-f", "inet"]).output,
                 // Never "connect in Spotify": an app that does not look like a VPN is not named.
                 app: VPNApp().selected.flatMap { VPNApp.looksLikeVPN($0) ? VPNApp.name($0) : nil })
    }

    static let offline = "Pas de connexion internet"

    static func vpnCheck(ipv4: String, ipv6: String, table: String, app: String? = nil) -> Check {
        func interface(_ route: String) -> Substring? { route.firstMatch(of: /interface: (\S+)/)?.1 }
        guard let v4 = interface(ipv4) else { return Check(.warning, "VPN", offline) }
        guard Routes.isTunnel(v4) else { return Check(.warning, "VPN", "Non connecté : " + (app.map { "connecte-toi dans \($0)" } ?? "connecte ton VPN")) }
        if let v6 = interface(ipv6), !Routes.isTunnel(v6), v6 != "lo0" {
            return Check(.warning, "VPN", "Connecté, mais le trafic IPv6 passe à côté")
        }
        guard let outside = Routes.outsideVPN(table) else {
            return Check(.warning, "VPN", "Connecté, mais les routes sont impossibles à vérifier")
        }
        if !outside.isEmpty {
            return Check(.danger, "VPN", "Ce réseau détourne du trafic hors du VPN : \(outside.prefix(5).joined(separator: ", ")). Change de réseau.")
        }
        return Check(.ok, "VPN", "Le trafic passe par un VPN")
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
        guard lsof.contains("COMMAND"), let services else { return Check(.warning, "Ports TCP", "Impossible à vérifier") }
        let open = parsePorts(lsof) + services
        if open.isEmpty { return Check(.ok, "Ports TCP", "Aucun service connu n'est ouvert") }
        let list = open.joined(separator: ", ")
        guard blocked else { return Check(.warning, "Ports TCP", "Visibles depuis le réseau : \(list)") }
        return open.contains { $0.hasPrefix("com.docke") }
            ? Check(.warning, "Ports TCP", "Docker expose des ports, filtrés par le pare-feu. Arrête-le si tu ne t'en sers pas : \(list)")
            : Check(.ok, "Ports TCP", "Filtrés par le pare-feu : \(list)")
    }

    static func fileVault() -> Check {
        run("/usr/bin/fdesetup", ["status"]).output.contains("FileVault is On")
            ? Check(.ok, "Disque", "Chiffré par FileVault")
            : Check(.danger, "Disque", "FileVault non confirmé")
    }

    static func lockCheck(_ output: String) -> Check {
        if output.contains("immediate") { return Check(.ok, "Verrouillage", "Immédiat") }
        if let match = output.firstMatch(of: /delay is (\d+) seconds/), let seconds = Int(match.1) {
            let text = seconds < 60 ? "\(seconds) s" : "\(seconds / 60) min"
            return Check(seconds <= 60 ? .ok : .warning, "Verrouillage", "Mot de passe demandé \(text) après la veille")
        }
        return Check(.warning, "Verrouillage", "Mot de passe après la veille non confirmé")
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
        guard FileManager.default.fileExists(atPath: path + "/.git") else { return "sans git" }
        let remotes = git(path, ["remote"])
        guard remotes.ok else { return "illisible" }
        if remotes.output.isEmpty { return "aucun dépôt distant" }
        if definesFilters(path) { return "filtres git personnalisés, non vérifié" }
        // Branches, plus commits made on no branch. An empty repository has no HEAD.
        let head = git(path, ["rev-parse", "-q", "--verify", "HEAD"]).ok ? ["HEAD"] : []
        let status = git(path, ["status", "--porcelain", "--ignore-submodules=all", "--untracked-files=normal"])
        let unpushed = git(path, ["rev-list", "--count", "--branches"] + head + ["--not", "--remotes"])
        let files = git(path, ["ls-files", "-v"])
        guard status.ok, unpushed.ok, files.ok, let stashes = localStashes(path),
              let ahead = Int(unpushed.output.trimmingCharacters(in: .whitespacesAndNewlines))
        else { return "illisible" }
        let dirty = status.output.split(separator: "\n").count
        // A lowercase tag marks a file whose changes git was told to hide (assume-unchanged).
        let hidden = files.output.split(separator: "\n").filter { $0.first?.isLowercase == true }.count
        var notes: [String] = []
        if dirty > 0 { notes.append("\(dirty) non commité\(dirty > 1 ? "s" : "")") }
        if ahead > 0 { notes.append("\(ahead) commit\(ahead > 1 ? "s" : "") non poussé\(ahead > 1 ? "s" : "")") }
        if stashes > 0 { notes.append("\(stashes) stash non sauvegardé\(stashes > 1 ? "s" : "")") }
        if hidden > 0 { notes.append("\(hidden) fichier\(hidden > 1 ? "s" : "") masqué\(hidden > 1 ? "s" : "") à git") }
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
            return Check(.warning, "Sauvegarde", "Impossible de lire \(ProjectsFolder.display(root)) : choisis ton dossier de projets avec l'engrenage")
        }
        // The chosen folder may be a single project instead of a folder of projects.
        if names.contains(".git") {
            return backupIssue(root.path).map { Check(.warning, "Sauvegarde", "\(root.lastPathComponent) (\($0))") }
                ?? Check(.ok, "Sauvegarde", "\(root.lastPathComponent) est poussé")
        }
        let projects = names.sorted().filter { name in
            var isDirectory: ObjCBool = false
            return !name.hasPrefix(".") && FileManager.default.fileExists(atPath: root.appendingPathComponent(name).path, isDirectory: &isDirectory)
                && isDirectory.boolValue
        }
        // Nothing was checked: that must not look like a good result.
        if projects.isEmpty { return Check(.warning, "Sauvegarde", "Aucun projet dans \(ProjectsFolder.display(root))") }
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
        return risky.isEmpty ? Check(.ok, "Sauvegarde", "Tous les projets sont poussés")
                             : Check(.warning, "Sauvegarde", risky.joined(separator: "\n"))
    }
}
