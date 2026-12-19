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
        let firewall = Firewall.read()
        return [firewallCheck(firewall), vpn(), supabase ?? Supabase.check(),
                ports(blocked: firewall?.blocksAll == true), fileVault(), screenLock(), backups()]
    }

    static func firewallCheck(_ state: Firewall.State?) -> Check {
        guard let state else { return Check(.danger, "Pare-feu", "État illisible") }
        switch state.level {
        case 2: return Check(.ok, "Pare-feu", "Bloque toutes les connexions entrantes" + (state.stealth ? ", mode furtif" : ""))
        case 1: return Check(.warning, "Pare-feu", "Activé, mais accepte les apps autorisées")
        default: return Check(.danger, "Pare-feu", "Désactivé")
        }
    }

    static func vpn() -> Check {
        // Ask for a public address: a full-tunnel VPN can leave the default route untouched.
        let route = run("/sbin/route", ["-n", "get", "1.1.1.1"]).output
        guard let match = route.firstMatch(of: /interface: (\S+)/) else {
            return Check(.warning, "VPN", "Pas de connexion internet")
        }
        return match.1.hasPrefix("utun") || match.1.hasPrefix("ipsec") || match.1.hasPrefix("ppp")
            ? Check(.ok, "VPN", "Le trafic passe par un VPN")
            : Check(.warning, "VPN", "Non connecté : ouvre NordVPN et connecte-toi")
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
        let open = parsePorts(run("/usr/sbin/lsof", ["-nP", "-iTCP", "-sTCP:LISTEN"]).output)
        if open.isEmpty { return Check(.ok, "Ports ouverts", "Aucun") }
        let list = open.joined(separator: ", ")
        return blocked
            ? Check(.ok, "Ports ouverts", "Filtrés par le pare-feu : \(list)")
            : Check(.warning, "Ports ouverts", "Visibles depuis le réseau : \(list)")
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

    static func screenLock() -> Check { lockCheck(run("/usr/sbin/sysadminctl", ["-screenLock", "status"]).output) }

    static func backups() -> Check {
        let root = SharedState.realHome.appendingPathComponent("Projets")
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []).sorted()
        var risky: [String] = []
        for name in names where !name.hasPrefix(".") {
            let path = root.appendingPathComponent(name).path
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory), isDirectory.boolValue else { continue }
            func git(_ args: String...) -> CommandResult { run("/usr/bin/git", ["-C", path] + args, timeout: 20) }
            guard FileManager.default.fileExists(atPath: path + "/.git") else { risky.append("\(name) (sans git)"); continue }
            if git("remote").output.isEmpty { risky.append("\(name) (aucun dépôt distant)"); continue }
            let status = git("status", "--porcelain")
            let unpushed = git("log", "--branches", "--not", "--remotes", "--format=%h")
            guard status.ok, unpushed.ok else { risky.append("\(name) (illisible)"); continue }
            let dirty = status.output.split(separator: "\n").count
            let ahead = unpushed.output.split(separator: "\n").count
            var notes: [String] = []
            if dirty > 0 { notes.append("\(dirty) non commité\(dirty > 1 ? "s" : "")") }
            if ahead > 0 { notes.append("\(ahead) commit\(ahead > 1 ? "s" : "") non poussé\(ahead > 1 ? "s" : "")") }
            if !notes.isEmpty { risky.append("\(name) (\(notes.joined(separator: ", ")))") }
        }
        return risky.isEmpty ? Check(.ok, "Sauvegarde", "Tous les projets sont poussés")
                             : Check(.warning, "Sauvegarde", risky.joined(separator: "\n"))
    }
}
