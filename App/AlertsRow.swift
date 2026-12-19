import SwiftUI

/// The notification permission, in the settings. macOS asks only once: after that, only System Settings can change it.
struct AlertsRow: View {
    /// What talks to macOS, so that previews can replace it.
    struct System {
        var status: () async -> Notifier.Status = { await Notifier.shared.status() }
        var authorize: () async -> Bool = { await Notifier.shared.authorize() }
        var openSettings: () -> Void = { Notifier.openSettings() }
    }

    var system = System()
    @State private var status: Notifier.Status?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: status == .refused ? "bell.slash.fill" : "bell.fill")
                .font(.title3).frame(width: 32)
                .foregroundStyle(status == .refused ? .orange : .secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Alertes VPN", "VPN alerts")).fontWeight(.semibold)
                Text(detail).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            Spacer()
            switch status {
            case .undecided: Button(tr("Autoriser", "Allow")) { Task { _ = await system.authorize(); status = await system.status() } }
            case .refused, .allowed: Button(tr("Réglages…", "Settings…"), action: system.openSettings)
            case nil: EmptyView()
            }
        }
        .padding(10)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
        .task { status = await system.status() }
        // Back from System Settings.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { status = await system.status() }
        }
    }

    private var detail: String {
        switch status {
        case .allowed: tr("Autorisées", "Allowed")
        case .refused: tr("Bloquées dans macOS", "Blocked in macOS")
        case .undecided: tr("Pas encore autorisées", "Not allowed yet")
        case nil: tr("Vérification…", "Checking…")
        }
    }
}
