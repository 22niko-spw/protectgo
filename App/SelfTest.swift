import Foundation

enum SelfTest {
    static func run() {
        var failures = 0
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
        expect(Audit.lockCheck("screenLock delay is 300 seconds").level == .warning, "flags a 5 min lock delay")
        expect(Audit.lockCheck("screenLock delay is immediate").level == .ok, "accepts an immediate lock")
        exit(failures == 0 ? 0 : 1)
    }
}
