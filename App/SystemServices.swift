import Foundation

/// macOS services run as root: lsof does not show them, and macOS hides netstat's socket list from third-party apps.
/// So the app tries to connect to their usual TCP ports on the Mac's own network addresses.
enum SystemServices {
    static var known: [(port: UInt16, name: String)] { [
        (21, "FTP"), (22, tr("Connexion à distance SSH", "SSH remote login")), (23, "Telnet"), (80, tr("Serveur web", "Web server")), (88, "Kerberos"),
        (139, tr("Partage de fichiers NetBIOS", "NetBIOS file sharing")), (443, tr("Serveur web HTTPS", "HTTPS web server")), (445, tr("Partage de fichiers", "File sharing")),
        (548, tr("Partage de fichiers AFP", "AFP file sharing")), (631, tr("Partage d'imprimante", "Printer sharing")), (2049, "NFS"), (3031, tr("Événements Apple distants", "Remote Apple events")),
        (3283, tr("Gestion à distance", "Remote management")), (5900, tr("Partage d'écran", "Screen sharing")), (5988, tr("Gestion à distance WBEM", "WBEM remote management")), (8021, tr("FTP relais", "FTP proxy")),
    ] }

    /// IPv4 addresses that other devices can reach: neither loopback nor the VPN tunnel.
    static func networkAddresses() -> [String]? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return nil }
        defer { freeifaddrs(list) }
        var addresses: [String] = []
        for item in sequence(first: list, next: { $0?.pointee.ifa_next }) {
            guard let entry = item?.pointee else { break }
            guard let address = entry.ifa_addr, address.pointee.sa_family == UInt8(AF_INET),
                  entry.ifa_flags & UInt32(IFF_UP) != 0, entry.ifa_flags & UInt32(IFF_LOOPBACK) == 0,
                  !Routes.isTunnel(String(cString: entry.ifa_name)) else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                addresses.append(String(cString: host))
            }
        }
        return addresses
    }

    static func accepts(_ address: String, _ port: UInt16, timeout: Int32 = 200) -> Bool {
        let descriptor = socket(AF_INET, SOCK_STREAM, 0)
        guard descriptor >= 0 else { return false }
        defer { close(descriptor) }
        _ = fcntl(descriptor, F_SETFL, O_NONBLOCK)
        var target = sockaddr_in()
        target.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        target.sin_family = sa_family_t(AF_INET)
        target.sin_port = port.bigEndian
        guard inet_pton(AF_INET, address, &target.sin_addr) == 1 else { return false }
        let result = withUnsafePointer(to: &target) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        if result == 0 { return true }
        guard errno == EINPROGRESS else { return false }
        var waiting = pollfd(fd: descriptor, events: Int16(POLLOUT), revents: 0)
        guard poll(&waiting, 1, timeout) == 1 else { return false }
        var failure: Int32 = 0
        var size = socklen_t(MemoryLayout<Int32>.size)
        return getsockopt(descriptor, SOL_SOCKET, SO_ERROR, &failure, &size) == 0 && failure == 0
    }

    /// nil when the network interfaces cannot be read.
    static func open() -> [String]? {
        guard let addresses = networkAddresses() else { return nil }
        return known.filter { service in addresses.contains { accepts($0, service.port) } }.map { "\($0.name) (\($0.port))" }
    }
}
