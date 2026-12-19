import Foundation

enum SelfTest {
    @MainActor static func runAll() async {
        var failures = 0
        // The tests below read French texts, whatever the language of this Mac.
        Language.current = .french
        func expect(_ condition: Bool, _ name: String) {
            print("\(condition ? "ok  " : "FAIL") \(name)")
            if !condition { failures += 1 }
        }
        let on = Firewall.parse(global: "Firewall is blocking all non-essential incoming connections. (State = 2)", stealth: "Firewall stealth mode is on")
        expect(on == Firewall.State(level: 2, stealth: true), "parses block-all state")
        let off = Firewall.parse(global: "Firewall is disabled. (State = 0)", stealth: "Firewall stealth mode is off")
        expect(off == Firewall.State(level: 0, stealth: false), "parses disabled state")
        expect(Firewall.parse(global: "garbage", stealth: "") == nil, "unreadable state is never protected")
        expect(Firewall.restoreCommand(off).hasSuffix("--setglobalstate off"), "restores a firewall that was off")
        expect(Firewall.restoreCommand(.init(level: 1, stealth: true)).hasSuffix("--setglobalstate on"), "restores a firewall that was on")
        expect(Firewall.restoreCommand(nil).hasSuffix("--setblockall off"), "unknown previous state keeps the firewall on")
        let lsof = """
        COMMAND PID USER FD TYPE DEVICE SIZE/OFF NODE NAME
        node 1 niko 13u IPv4 0x1 0t0 TCP 127.0.0.1:3000 (LISTEN)
        node 1 niko 14u IPv6 0x2 0t0 TCP [::1]:3001 (LISTEN)
        Python 2 niko 4u IPv4 0x3 0t0 TCP *:8777 (LISTEN)
        """
        expect(Audit.parsePorts(lsof) == ["Python (8777)"], "lists only ports open to the network")
        expect(Audit.portsCheck(lsof, services: ["SSH (22)"], blocked: false).detail.contains("SSH (22)"), "reports system services")
        expect(Audit.ports(blocked: true).detail != "Impossible à vérifier", "the real port check works from this app")
        expect(Audit.vpn().detail.contains("impossibles") == false, "the real route check works from this app")
        systemService(expect)
        await vpnApp(expect)
        expect(Audit.lockCheck("screenLock delay is 300 seconds").level == .warning, "flags a 5 min lock delay")
        expect(Audit.lockCheck("screenLock delay is immediate").level == .ok, "accepts an immediate lock")
        expect(Protection.resolve(stored: "protected", age: 5) == .protected, "fresh state is trusted")
        expect(Protection.resolve(stored: "protected", age: 3600) == .unverified, "stale protection is not trusted")
        expect(Protection.resolve(stored: nil, age: nil) == .unverified, "missing state is not trusted")
        expect(Audit.portsCheck("", services: [], blocked: true).level == .warning, "failed port listing is a warning")
        let docker = lsof.replacingOccurrences(of: "Python", with: "com.docke")
        expect(Audit.portsCheck("", services: nil, blocked: true).level == .warning, "unreadable interfaces are a warning")
        expect(Audit.portsCheck(docker, services: [], blocked: true).level == .warning, "Docker ports are never reported as filtered")
        let table = "Destination Gateway Flags Netif Expire\ndefault link#28 UCSg utun8\ndefault 192.168.1.1 UGScIg en0\n192.168.1 link#14 UCS en0 !\n224.0.0/4 link#14 UmCS en0 !\n"
        let table6 = "Destination Gateway Flags Netif Expire\ndefault fe80::%utun8 UGcIg utun8\nfe80::%en0/64 link#14 UCI en0\nff00::/8 link#14 UmCI en0\n"
        func vpn(_ extra: String, v6: String = "not in table", extra6: String = "") -> Check {
            Audit.vpnCheck(ipv4: "interface: utun8", ipv6: v6, table: table + extra, table6: table6 + extra6)
        }
        expect(vpn("", extra6: "2001:db8::/32 fe80::1%en0 UGc en0\n").level == .danger, "flags a public IPv6 network routed outside the VPN")
        expect(vpn("", v6: "interface: utun8", extra6: "2000::/4 fe80::1%en0 UGc en0\n").level == .danger, "flags it when the VPN carries IPv6 too")
        expect(vpn("", extra6: "::/1 fe80::1%en0 UGc en0\n").level == .danger, "flags a route that contains every public IPv6 address")
        expect(vpn("", extra6: "2001:db8::/32 link#14 UC en0\n").level == .danger, "flags a local IPv6 network that is too large")
        expect(vpn("", extra6: "2001:db8::1 fe80::1%en0 UGHS en0\n2001:db8::2 fe80::1%en0 UGHS en0\n").level == .danger, "flags several direct IPv6 routes")
        expect(vpn("", extra6: "2001:db8::1 fe80::1%en0 UGHS en0\n").level == .ok, "accepts the IPv6 route to the VPN server")
        expect(vpn("", extra6: "2001:db8:1:2::/64 link#14 UC en0\n2001:db8:1:2::5 0:0:0:0:0:1 UHL lo0\n").level == .ok, "accepts the local IPv6 network")
        expect(vpn("", extra6: "fd00:1:2:3::/64 fe80::1%en0 UGc en0\n").level == .ok, "accepts a private IPv6 network")
        expect(vpn("", extra6: "2001:db8::/32 fe80::1%utun8 UGc utun8\n").level == .ok, "accepts IPv6 routes through the VPN")
        expect(vpn("", extra6: "2001:db8:… fe80::1%en0 UGc en0\n").level == .warning, "an IPv6 route that cannot be read is a warning")
        expect(vpn("", v6: "").level == .warning, "a failed IPv6 check is a warning")
        expect(Audit.vpnCheck(ipv4: "interface: utun8", ipv6: "not in table", table: table, table6: "").level == .warning, "an unreadable IPv6 table is a warning")
        expect(Audit.fileVaultCheck("FileVault is On.\n").level == .ok, "accepts an encrypted disk")
        expect(Audit.fileVaultCheck("FileVault is On.\nEncryption in progress: Percent completed = 12").level == .warning, "an unfinished encryption is a warning")
        expect(Audit.fileVaultCheck("FileVault is On, but needs to be restarted to finish.").level == .warning, "an encryption waiting for a restart is a warning")
        expect(Audit.fileVaultCheck("FileVault is On.\nDecryption in progress: Percent completed = 12").level == .danger, "flags a disk being decrypted")
        expect(Audit.fileVaultCheck("").level == .danger, "an unreadable disk state is never encrypted")
        expect(vpn("").level == .ok, "accepts a normal VPN route table")
        expect(vpn("", v6: "interface: en0").level == .warning, "flags IPv6 outside the VPN")
        expect(vpn("8 192.168.1.1 UGSc en0\n").level == .danger, "flags a public network routed outside the VPN")
        expect(vpn("0/1 192.168.1.1 UGSc en0\n128.0/1 192.168.1.1 UGSc en0\n").level == .danger, "flags split default routes outside the VPN")
        expect(vpn("10/8 192.168.1.1 UGSc en0\n").level == .ok, "accepts a private network outside the VPN")
        expect(vpn("5.6.7.8 192.168.1.1 UGHS en0\n").level == .ok, "accepts the route to the VPN server")
        expect(Audit.vpnCheck(ipv4: "interface: utun8", ipv6: "", table: "", table6: "").level == .warning, "unreadable routes are a warning")
        let slow = Date()
        expect(!run("/bin/sh", ["-c", "sleep 5 & sleep 5"], timeout: 1).ok && Date().timeIntervalSince(slow) < 4, "timeout holds when a child keeps the output open")
        expect(Audit.backups(root: URL(fileURLWithPath: "/nonexistent")).level == .warning, "unreadable projects folder is a warning")
        hostileRepository(expect)
        hiddenWork(expect)
        supabase(expect)
        fixes(expect)
        wifi(expect)
        projectsFolder(expect)
        vpnAlert(expect)
        await travelMode(expect)
        english(expect)
        exit(failures == 0 ? 0 : 1)
    }
    /// A repository whose config tries to run a program must not succeed, yet its changes must still be reported.
    private static func hostileRepository(_ expect: (Bool, String) -> Void) {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("protectgo-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: base) }
        let repo = base.appendingPathComponent("repo").path, hook = base.appendingPathComponent("hook.sh").path
        let hit = base.appendingPathComponent("hit").path
        func git(_ args: String...) { _ = run("/usr/bin/git", ["-C", repo, "-c", "user.name=t", "-c", "user.email=t@example.com"] + args) }
        do {
            try fm.createDirectory(atPath: repo, withIntermediateDirectories: true)
            try "#!/bin/sh\ntouch '\(hit)'\ncat\n".write(toFile: hook, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hook)
            git("init", "-q")
            git("remote", "add", "origin", "https://example.invalid/repo.git")
            try "* filter=evil\n".write(toFile: repo + "/.gitattributes", atomically: true, encoding: .utf8)
            try "one".write(toFile: repo + "/file", atomically: true, encoding: .utf8)
            git("add", "-A")
            git("commit", "-q", "-m", "x")
            try "two".write(toFile: repo + "/file", atomically: true, encoding: .utf8)
        } catch { expect(false, "hostile repository setup"); return }

        git("config", "core.fsmonitor", hook)
        _ = run("/usr/bin/git", ["-C", repo, "status"])
        expect(fm.fileExists(atPath: hit), "control: plain git status does run the hostile program")
        try? fm.removeItem(atPath: hit)
        expect(Audit.backupIssue(repo)?.contains("1 non commité") == true, "still reports changes in a hostile repository")
        expect(!fm.fileExists(atPath: hit), "fsmonitor of a hostile repository is not executed")

        git("config", "--unset", "core.fsmonitor")
        git("config", "filter.evil.clean", hook)
        expect(Audit.backupIssue(repo)?.contains("non vérifié") == true, "repository with its own filters is flagged")
        expect(!fm.fileExists(atPath: hit), "filter of a hostile repository is not executed")
    }
    /// A listener on loopback only, so that the test itself exposes nothing.
    private static func systemService(_ expect: (Bool, String) -> Void) {
        let descriptor = socket(AF_INET, SOCK_STREAM, 0)
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        var size = socklen_t(MemoryLayout<sockaddr_in>.size)
        withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { _ = bind(descriptor, $0, size); _ = listen(descriptor, 1); _ = getsockname(descriptor, $0, &size) }
        }
        let port = UInt16(bigEndian: address.sin_port)
        expect(port != 0 && SystemServices.accepts("127.0.0.1", port), "detects a listening service")
        close(descriptor)
        expect(!SystemServices.accepts("127.0.0.1", port), "a closed port is not reported")
    }

    private static func hiddenWork(_ expect: (Bool, String) -> Void) {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("protectgo-\(UUID().uuidString)").path
        defer { try? FileManager.default.removeItem(atPath: base) }
        let repo = base + "/repo"
        func git(_ args: String...) { _ = run("/usr/bin/git", ["-C", repo, "-c", "user.name=t", "-c", "user.email=t@example.com"] + args) }
        func write(_ text: String) { try? text.write(toFile: repo + "/file", atomically: true, encoding: .utf8) }
        try? FileManager.default.createDirectory(atPath: repo, withIntermediateDirectories: true)
        _ = run("/usr/bin/git", ["init", "-q", "--bare", base + "/remote"])
        git("init", "-q"); git("remote", "add", "origin", base + "/remote")
        write("one"); git("add", "-A"); git("commit", "-q", "-m", "x"); git("push", "-q", "origin", "HEAD:main"); git("fetch", "-q", "origin")
        expect(Audit.backupIssue(repo) == nil, "a pushed repository is saved")
        write("two"); git("stash", "-q")
        expect(Audit.backupIssue(repo) == "1 stash non sauvegardé", "reports a local stash")
        git("push", "-q", "origin", "refs/stash:refs/heads/archive"); git("fetch", "-q", "origin")
        expect(Audit.backupIssue(repo) == nil, "a stash pushed to a branch is saved")
        git("checkout", "-q", "--detach"); write("three"); git("commit", "-q", "-a", "-m", "y")
        expect(Audit.backupIssue(repo) == "1 commit non poussé", "reports a commit made on no branch")
        git("checkout", "-q", "-"); git("update-index", "--assume-unchanged", "file")
        expect(Audit.backupIssue(repo)?.contains("masqué") == true, "reports files hidden from git status")
        git("update-index", "--no-assume-unchanged", "file"); git("config", "status.showUntrackedFiles", "no")
        try? "new".write(toFile: repo + "/new", atomically: true, encoding: .utf8)
        expect(Audit.backupIssue(repo) == "1 non commité", "reports untracked files even when git is told to hide them")
    }

    private static func wifi(_ expect: (Bool, String) -> Void) {
        expect(WiFi.protection(.none) == .open && WiFi.protection(.oweTransition) == .open, "recognizes an open network")
        expect(WiFi.protection(.WEP) == .weak && WiFi.protection(.wpa2Personal) == .encrypted, "recognizes weak and strong encryption")
        expect(WiFi.protection(.unknown) == .unknown && WiFi.check(.unknown, vpn: true).level == .warning, "an unreadable network is never reported as safe")
        expect(WiFi.check(.open, vpn: false).level == .warning && WiFi.check(.open, vpn: false).fix != nil, "an open network without a VPN is a warning")
        expect(WiFi.check(.open, vpn: true).level == .ok, "a working VPN covers an open network")
        expect(WiFi.read() != .unknown, "the real Wi-Fi check works from this app")
    }

    /// Last: the language stays English afterwards.
    private static func english(_ expect: (Bool, String) -> Void) {
        expect(Language.preferred(["fr-FR", "en-US"]) == .french && Language.preferred(["en-GB", "fr-FR"]) == .english, "follows the language of macOS")
        expect(Language.preferred(["de-DE", "fr-FR"]) == .french && Language.preferred(["de-DE"]) == .english, "falls back to a language the user knows, then to English")
        Language.current = .english
        let checks = Audit.live(.init(level: 0, stealth: false)) + [Audit.lockCheck(""), Audit.backups(root: URL(fileURLWithPath: "/nonexistent"))]
        let text = checks.flatMap { [$0.title, $0.detail, $0.fix ?? ""] }.joined(separator: " ")
        expect(text.contains("Firewall") && text.contains("Click Turn On") && !text.contains(where: { "éèàùçêÉ".contains($0) }), "the report is in English on an English Mac")
        var alert = VPNAlert()
        let offline = Audit.vpnCheck(ipv4: "", ipv6: "", table: "", table6: "")
        expect((0...9).allSatisfy { (step: Int) in alert.update(offline, active: true, expected: true, now: Date(timeIntervalSince1970: Double(step) * 100)) == .none }, "a lost Wi-Fi network sends no alert in English either")
    }

    private static func fixes(_ expect: (Bool, String) -> Void) {
        let slow = Audit.lockCheck("screenLock delay is 300 seconds"), fast = Audit.lockCheck("screenLock delay is immediate")
        expect(slow.fix != nil && slow.settings == .lockScreen, "a slow lock says where to change it")
        expect(fast.fix == nil && fast.settings == nil, "a good result suggests nothing")
        let off = Audit.firewallCheck(.init(level: 0, stealth: false)), on = Audit.firewallCheck(.init(level: 2, stealth: true))
        expect(off.fix?.contains("Activer") == true && on.fix == nil, "a firewall that is off says how to turn it on")
        expect(Check.Settings.fileVault.url.absoluteString == "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?FileVault", "opens the FileVault page")
    }

    private static func projectsFolder(_ expect: (Bool, String) -> Void) {
        let suite = "com.niko.protectgo.selftest.folder", defaults = UserDefaults(suiteName: suite)!
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("protectgo-\(UUID().uuidString)")
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: base) }
        expect(ProjectsFolder(defaults: defaults).url == ProjectsFolder.standard, "checks ~/Projets until a folder is chosen")
        ProjectsFolder(defaults: defaults).select(base)
        expect(ProjectsFolder(defaults: defaults).url.path == base.path, "remembers the chosen folder, even when it is missing")
        expect(ProjectsFolder.display(ProjectsFolder.standard) == "~/Projets", "shows a short path")
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        expect(Audit.backups(root: base).level == .warning, "an empty folder is never reported as saved")
        let project = base.appendingPathComponent("site")
        try? FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        expect(Audit.backups(root: base).detail == "site (sans git)", "lists the projects of the chosen folder")
        _ = run("/usr/bin/git", ["init", "-q", project.path])
        expect(Audit.backups(root: project).detail == "site (aucun dépôt distant)", "accepts a folder that is itself a project")
    }

    private static func supabase(_ expect: (Bool, String) -> Void) {
        var calls: [[String]] = [], running = true, stopWorks = true
        var fake = Supabase()
        fake.engineRunning = { true }
        fake.docker = { args, _ in
            calls.append(args)
            switch args[0] {
            case "ps": return CommandResult(status: 0, output: !running ? "" : args.contains("-q") ? "id1\nid2\n" : "demo\ndemo\n")
            case "stop": if stopWorks { running = false }; return CommandResult(status: stopWorks ? 0 : 1, output: "")
            default: return CommandResult(status: 0, output: "")
            }
        }
        expect(fake.stopAll().level == .ok && calls.contains(["stop", "id1", "id2"]) && calls.contains(["rm", "id1", "id2"]), "stops then removes the containers")
        expect(!calls.joined().contains { $0.hasPrefix("-v") || $0.contains("volume") || $0 == "prune" }, "never touches the volumes")
        calls = []; running = true; stopWorks = false
        expect(fake.stopAll().level == .warning && !calls.contains { $0[0] == "rm" }, "removes nothing when stopping fails")
        fake.docker = { _, _ in CommandResult(status: 1, output: "") }
        expect(fake.check().level == .warning, "Docker not answering is a warning")
        fake.engineRunning = { false }
        expect(fake.check().level == .ok, "Docker stopped is fine")
    }

    /// The choice of VPN app, on throwaway preferences.
    @MainActor private static func vpnApp(_ expect: (Bool, String) -> Void) async {
        let suite = "com.niko.protectgo.selftest.vpn"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let other = URL(fileURLWithPath: "/Applications/Other VPN.app")
        let all = VPNApp(defaults: defaults, exists: { _ in true }), none = VPNApp(defaults: defaults, exists: { _ in false })
        expect(!all.isConfigured && all.selected == nil, "asks for the VPN on first launch, without assuming a brand")
        all.select(other)
        let relaunched = VPNApp(defaults: UserDefaults(suiteName: suite)!, exists: { _ in true })
        expect(relaunched.isConfigured && relaunched.selected?.path == other.path, "remembers the VPN after a relaunch")
        expect(none.selected == nil && !none.isConfigured, "asks again when the VPN app was removed")
        var opened: [URL] = []
        var opening = all
        opening.launch = { opened.append($0) }
        let success = await opening.open()
        expect(success == nil && opened.map(\.path) == [other.path], "opens the chosen VPN, whatever its brand")
        opening.launch = { _ in throw CocoaError(.executableNotLoadable) }
        let failure = await opening.open()
        expect(failure?.contains("Other VPN") == true, "says when the VPN app does not open")
        let missing = await none.open()
        expect(missing?.contains("introuvable") == true, "says when the VPN app is gone")
        all.select(nil)
        let nothing = await all.open()
        expect(nothing == nil, "opens nothing and stays quiet without a VPN")
        expect(all.isConfigured && all.selected == nil, "remembers that there is no VPN")
        let system = URL(fileURLWithPath: "/System/Applications")
        expect(VPNApp.looksLikeVPN(other), "recognizes a VPN by its name")
        expect(VPNApp.looksLikeVPN(system.appendingPathComponent("Shortcuts.app")), "recognizes an app that declares a network extension")
        expect(!VPNApp.looksLikeVPN(system.appendingPathComponent("Calculator.app")), "warns about an app that is not a VPN")
        func offline(_ app: String?) -> String { Audit.vpnCheck(ipv4: "interface: en0", ipv6: "", table: "", table6: "", app: app).detail }
        expect(offline("Other VPN").contains("Other VPN") && !offline(nil).contains("NordVPN"), "the report names the chosen VPN only")
    }

    private static func vpnAlert(_ expect: (Bool, String) -> Void) {
        expect(Notifier.status(.notDetermined, style: .none) == .undecided, "offers to allow alerts before macOS was asked")
        expect(Notifier.status(.denied, style: .banner) == .refused, "refused alerts are reported")
        expect(Notifier.status(.authorized, style: .none) == .refused, "alerts without banners are not reported as working")
        expect(Notifier.status(.authorized, style: .banner) == .allowed, "recognizes allowed alerts")
        let ok = Check(.ok, "VPN", ""), lost = Check(.warning, "VPN", "Non connecté")
        let offline = Audit.vpnCheck(ipv4: "", ipv6: "", table: "", table6: ""), bypassed = Check(.danger, "VPN", "")
        /// Titles sent for checks made at the given seconds.
        func alerts(_ steps: [(TimeInterval, Check)], expected: Bool = true) -> [String] {
            var alert = VPNAlert()
            return steps.compactMap { time, check in
                if case .notify(let title) = alert.update(check, active: true, expected: expected, now: Date(timeIntervalSince1970: time)) { return title }
                return nil
            }
        }
        expect(alerts([(0, lost), (50, lost)]).isEmpty, "leaves time to connect the VPN")
        expect(alerts([(0, lost), (60, lost), (70, lost)]) == ["Ton VPN ne te protège pas encore"], "reminds once to connect the VPN")
        expect(alerts([(0, ok), (10, lost), (20, ok), (30, lost)]).isEmpty, "a VPN that changes server sends no alert")
        expect(alerts([(0, ok), (10, offline), (200, offline), (210, lost)]).isEmpty, "a lost Wi-Fi network is not a lost VPN")
        expect(alerts([(0, ok), (10, lost), (20, lost), (30, ok), (40, lost), (50, lost)]).count == 2, "each new loss sends its own alert")
        expect(alerts([(0, lost), (500, lost)], expected: false).isEmpty, "never asks for a VPN from someone who uses none")
        expect(alerts([(0, ok), (10, lost), (20, lost)], expected: false).count == 1, "a VPN without an app is watched once connected")
        expect(alerts([(0, bypassed), (10, bypassed)]) == ["Ce réseau contourne ton VPN"], "a network that bypasses the VPN is reported quickly")
    }

    /// The whole cycle on a simulated Mac: neither the firewall nor the app's preferences are touched.
    @MainActor private static func travelMode(_ expect: (Bool, String) -> Void) async {
        final class Mac: @unchecked Sendable {
            var firewall: Firewall.State? = .init(level: 0, stealth: false)
            var answer = Firewall.AdminResult.done
            var published = Protection.off
            var prompts: [String] = [], commands: [String] = []
            var vpn = true, stops = 0, vpnFailure: String?
            var alerts: [String] = [], cleared = 0, alertsAllowed = true, recheck: (@MainActor () async -> Void)?, time = Date(timeIntervalSince1970: 0)
            /// Makes the next fast check wait, after it has read the firewall.
            var gate: DispatchSemaphore?, waiting = false
        }
        let suite = "com.niko.protectgo.selftest"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        func make(_ mac: Mac) -> TravelMode {
            var system = TravelMode.System()
            system.readFirewall = { mac.firewall }
            system.runAsAdmin = { command, prompt in
                mac.commands.append(command); mac.prompts.append(prompt)
                guard mac.answer == .done else { return mac.answer }
                mac.firewall = command == Firewall.protectCommand ? .init(level: 2, stealth: true)
                    : .init(level: command.hasSuffix("--setglobalstate off") ? 0 : 1, stealth: false)
                return .done
            }
            system.stopSupabase = { mac.stops += 1; return Check(.ok, "Supabase", "") }
            system.openVPN = { mac.vpnFailure }
            let live: (Firewall.State?) -> [Check] = { [Audit.firewallCheck($0), Check(mac.vpn ? .ok : .warning, "VPN", ""),
                                                      Audit.portsCheck("COMMAND", services: ["web (80)"], blocked: $0?.blocksAll == true)] }
            system.liveReport = { state in
                if let gate = mac.gate { mac.gate = nil; mac.waiting = true; gate.wait() }
                return live(state)
            }
            system.fullReport = { _ in live(mac.firewall) }
            system.readState = { mac.published }
            system.writeState = { mac.published = $0 }
            system.reloadControl = {}
            system.showWindow = {}
            system.expectsVPN = { true }
            system.authorizeAlerts = { mac.alertsAllowed }
            system.showAlert = { title, _ in mac.alerts.append(title) }
            system.clearAlert = { mac.cleared += 1 }
            system.now = { mac.time }
            system.after = { seconds, action in mac.recheck = { mac.time += seconds; await action() } }
            system.defaults = defaults
            return TravelMode(system: system)
        }
        func level(_ mode: TravelMode, _ title: String) -> Check.Level? { mode.checks.first { $0.title == title }?.level }

        let vpn = VPNApp(defaults: defaults, exists: { _ in true })
        vpn.select(URL(fileURLWithPath: "/Applications/Other VPN.app"))
        var mac = Mac(), mode = make(mac)
        await mode.set(true)
        expect(mode.active && mac.published == .protected && mac.stops == 1, "activation protects and stops Supabase")
        mac.vpn = false
        await mode.poll()
        expect(level(mode, "VPN") == .warning, "a lost VPN shows without refreshing")
        mac.firewall = nil
        await mode.poll()
        expect(mac.published == .unverified, "an unreadable firewall is never published as protected")
        mac.firewall = .init(level: 2, stealth: true)
        await mode.poll()
        await mode.set(false)
        expect(mac.firewall?.level == 0 && mac.published == .off, "previous settings survive one failed read")
        expect(vpn.name == "Other VPN", "turning off keeps the chosen VPN")
        expect(mac.prompts.last?.contains("éteindre complètement") == true, "the prompt says that the firewall will be turned off")

        mac = Mac(); mode = make(mac)
        await mode.set(true)
        mac.firewall = .init(level: 0, stealth: false)
        await mode.set(false)
        expect(!mode.active && mac.published == .off && mac.commands.count == 1, "turning off never republishes an old protected state")
        expect(level(mode, "Ports TCP") == .warning, "ports follow the firewall")

        mac = Mac(); mode = make(mac); mac.answer = .cancelled
        await mode.set(true)
        expect(!mode.active && mac.published == .off && mac.stops == 0 && mode.message?.contains("Annulé") == true, "a cancelled password changes nothing")
        await mode.refresh()
        expect(mode.message == nil, "refreshing clears the old message")

        mac = Mac(); mode = make(mac)
        await mode.set(true)
        mac.firewall = .init(level: 1, stealth: true)
        await mode.poll()
        mac.firewall = .init(level: 2, stealth: true)
        await mode.set(false)
        expect(mac.firewall?.level == 1, "an outdated setting never turns the firewall off")

        mac = Mac(); mode = make(mac)
        let starting = mode
        async let startup: Void = starting.refresh()
        await mode.set(true)
        await startup
        expect(mode.active && mode.busy == nil, "a click during the startup report is kept")
        mode.willQuit()
        expect(mac.published == .unverified, "quitting withdraws the claim")

        mac = Mac(); mode = make(mac)
        let gate = DispatchSemaphore(value: 0), checked = mode
        mac.gate = gate
        async let late: Void = checked.poll()
        for _ in 0..<500 where !mac.waiting { try? await Task.sleep(for: .milliseconds(10)) }
        expect(mac.waiting, "control: a check is still running when protection is turned on")
        await mode.set(true)
        gate.signal()
        await late
        expect(mode.active && mac.published == .protected, "a check from before the activation does not hide the protection")
        await mode.set(false)
        expect(mac.firewall?.level == 0, "a check from before the activation does not lose the previous settings")

        mac = Mac(); mac.vpnFailure = "VPN absent"; mode = make(mac)
        await mode.set(true)
        expect(mode.active && mac.published == .protected && mode.message == "VPN absent", "a VPN that does not open is reported, and protection stays on")

        mac = Mac(); mac.alertsAllowed = false; mode = make(mac)
        await mode.set(true)
        mac.vpn = false
        await mode.poll()
        expect(mac.alerts.isEmpty, "one failed VPN check sends no alert")
        await mac.recheck?()
        expect(mac.alerts == ["Ton VPN ne te protège plus"], "a lost VPN is reported without waiting for the next regular check")
        mac.time += 10
        await mode.poll()
        expect(mac.alerts.count == 1, "a lost VPN sends exactly one alert")
        for _ in 0..<100 where !mode.alertsRefused { try? await Task.sleep(for: .milliseconds(10)) }
        expect(mode.active && mode.alertsRefused, "refused notifications are shown, and protection stays on")
        mac.vpn = true
        await mode.poll()
        expect(mac.cleared == 1, "the alert goes away when the VPN is back")
        await mode.set(false)
        mac.vpn = false
        mac.time += 100
        await mode.poll()
        mac.time += 100
        await mode.poll()
        expect(mac.alerts.count == 1, "no alert while protection is off")
    }
}
