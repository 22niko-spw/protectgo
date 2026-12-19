import Foundation

/// Finds IPv4 traffic that a network could pull out of the VPN by announcing more specific routes ("TunnelVision").
enum Routes {
    private static let reserved: [(UInt32, Int)] = [
        (0x0A00_0000, 8), (0x6440_0000, 10), (0x7F00_0000, 8), (0xA9FE_0000, 16),
        (0xAC10_0000, 12), (0xC0A8_0000, 16), (0xE000_0000, 4), (0xF000_0000, 4),
    ]

    static func isTunnel(_ interface: some StringProtocol) -> Bool {
        ["utun", "ipsec", "ppp"].contains { interface.hasPrefix($0) }
    }

    /// netstat shortens networks: "8" is 8.0.0.0/8, "128.0/1" is 128.0.0.0/1.
    static func parse(_ destination: Substring, isHost: Bool) -> (address: UInt32, length: Int)? {
        let parts = destination.split(separator: "/")
        guard let network = parts.first else { return nil }
        let octets = network.split(separator: ".").compactMap { UInt32($0) }
        guard !octets.isEmpty, octets.count <= 4, octets.count == network.split(separator: ".").count,
              octets.allSatisfy({ $0 <= 255 }) else { return nil }
        var address: UInt32 = 0
        for index in 0..<4 { address = address << 8 | (index < octets.count ? octets[index] : 0) }
        let length = parts.count > 1 ? Int(parts[1]) : isHost ? 32 : octets.count * 8
        guard let length, (0...32).contains(length) else { return nil }
        return (address, length)
    }

    static func isPublic(_ address: UInt32, _ length: Int) -> Bool {
        !reserved.contains { base, size in length >= size && address >> (32 - UInt32(size)) == base >> (32 - UInt32(size)) }
    }

    /// nil when the table cannot be read. Scoped (I) and cloned (W) routes do not redirect ordinary traffic.
    static func outsideVPN(_ netstat: String) -> [String]? {
        guard netstat.contains("Destination") else { return nil }
        var networks: [String] = [], hosts: [String] = []
        for line in netstat.split(separator: "\n") {
            let fields = line.split(separator: " ", omittingEmptySubsequences: true)
            guard fields.count >= 4, fields[2].hasPrefix("U"), !fields[2].contains("I"), !fields[2].contains("W"),
                  !isTunnel(fields[3]), !fields[3].hasPrefix("lo"),
                  let route = parse(fields[0], isHost: fields[2].contains("H")), isPublic(route.address, route.length)
            else { continue }
            if route.length == 32 { hosts.append(String(fields[0])) } else { networks.append(String(fields[0])) }
        }
        // A VPN may keep one direct route, to its own server.
        return networks + (hosts.count > 1 ? hosts : [])
    }
}
