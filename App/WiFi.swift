import CoreWLAN

/// How the current Wi-Fi network is protected. Unlike its name, this needs no access to the user's location.
enum WiFi {
    enum Protection: Equatable { case off, disconnected, open, weak, encrypted, unknown }

    static func read() -> Protection {
        guard let interface = CWWiFiClient.shared().interface(), interface.powerOn() else { return .off }
        guard interface.wlanChannel() != nil, interface.interfaceMode() == .station else { return .disconnected }
        return protection(interface.security())
    }

    static func protection(_ security: CWSecurity) -> Protection {
        switch security {
        // "Transition" networks also accept unencrypted connections.
        case .none, .oweTransition: .open
        case .WEP, .dynamicWEP, .wpaPersonal, .wpaEnterprise: .weak
        case .wpaPersonalMixed, .wpa2Personal, .personal, .wpaEnterpriseMixed, .wpa2Enterprise, .enterprise,
             .wpa3Personal, .wpa3Enterprise, .wpa3Transition, .OWE: .encrypted
        default: .unknown
        }
    }

    /// With a VPN that works, the traffic is encrypted whatever the network does.
    static func check(_ protection: Protection, vpn: Bool) -> Check {
        let title = tr("Wifi", "Wi-Fi")
        let fix = tr("Connecte ton VPN, ou utilise le partage de connexion de ton téléphone.", "Connect your VPN, or use your phone's hotspot.")
        switch protection {
        case .off: return Check(.ok, title, tr("Éteint", "Off"))
        case .disconnected: return Check(.ok, title, tr("Aucun réseau rejoint", "No network joined"))
        case .encrypted: return Check(.ok, title, tr("Réseau chiffré", "Encrypted network"))
        case .open where vpn: return Check(.ok, title, tr("Réseau ouvert, mais ton trafic passe par le VPN", "Open network, but your traffic goes through the VPN"))
        case .weak where vpn: return Check(.ok, title, tr("Chiffrement dépassé, mais ton trafic passe par le VPN", "Outdated encryption, but your traffic goes through the VPN"))
        case .open: return Check(.warning, title, tr("Réseau ouvert : ce qui n'est pas chiffré peut être lu autour de toi", "Open network: people nearby can read what is not encrypted"), fix: fix)
        case .weak: return Check(.warning, title, tr("Chiffrement dépassé, facile à casser", "Outdated encryption, easy to break"), fix: fix)
        case .unknown: return Check(.warning, title, tr("Protection du réseau impossible à vérifier", "The network's protection cannot be checked"), fix: fix)
        }
    }
}
