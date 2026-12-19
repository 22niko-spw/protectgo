import SwiftUI

/// Shown on first launch, then from the gear button.
struct VPNSetupView: View {
    /// What is selected on screen. Nothing is saved before "Continue" or "Save".
    enum Choice: Equatable { case undecided, none, app(URL) }

    @State var choice: Choice
    @State var folder: URL
    let firstTime: Bool
    /// What the app is doing meanwhile, for instance after a click in Control Center.
    let status: String?
    var alerts = AlertsRow.System()
    let cancel: () -> Void
    let save: (_ vpn: URL?, _ folder: URL) -> Void

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            if firstTime {
                Image(systemName: "network.badge.shield.half.filled")
                    .font(.system(size: 44)).foregroundStyle(.secondary).accessibilityHidden(true)
            }
            VStack(spacing: 6) {
                Text(firstTime ? tr("Quel VPN utilises-tu ?", "Which VPN do you use?") : tr("Réglages", "Settings")).font(.title2.bold())
                Text(firstTime ? tr("ProtectGo l'ouvrira à chaque activation. Tu pourras en changer avec l'engrenage.", "ProtectGo will open it on every activation. You can change it with the gear.")
                     : tr("Les changements s'appliquent sans redémarrer.", "Changes apply without restarting."))
                    .foregroundStyle(.secondary)
            }
            VStack(spacing: 10) {
                appRow
                if case .app(let url) = choice, !VPNApp.looksLikeVPN(url) {
                    Label(tr("\(VPNApp.name(url)) ne ressemble pas à un VPN. Vérifie ton choix.", "\(VPNApp.name(url)) does not look like a VPN. Check your choice."), systemImage: "exclamationmark.triangle.fill")
                        .font(.callout).foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Toggle(tr("Je n'utilise pas de VPN", "I do not use a VPN"), isOn: Binding(
                    get: { choice == .none },
                    set: { choice = $0 ? .none : .undecided }))
                if choice == .none {
                    Text(tr("Le pare-feu te protégera quand même, mais ton trafic passera directement par le réseau wifi.", "The firewall will still protect you, but your traffic will go straight through the Wi-Fi network."))
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // On first launch, macOS asks by itself when protection is turned on.
                if !firstTime {
                    AlertsRow(system: alerts).padding(.top, 10)
                    ProjectsRow(folder: $folder)
                }
            }
            .frame(width: 340)
            Spacer()
            HStack {
                if !firstTime { Button(tr("Annuler", "Cancel"), action: cancel).keyboardShortcut(.cancelAction) }
                if let status { Text(status).font(.caption).foregroundStyle(.secondary) }
                Spacer()
                Button(firstTime ? tr("Continuer", "Continue") : tr("Enregistrer", "Save")) {
                    if case .app(let url) = choice { save(url, folder) } else { save(nil, folder) }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(choice == .undecided)
            }
        }
        .multilineTextAlignment(.center)
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var appRow: some View {
        if case .app(let url) = choice {
            HStack(spacing: 10) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 32, height: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(VPNApp.name(url)).fontWeight(.semibold).lineLimit(1)
                    if !firstTime { Text(tr("Ton VPN", "Your VPN")).font(.callout).foregroundStyle(.secondary) }
                }
                Spacer()
                Button(tr("Changer…", "Change…"), action: pick)
            }
            .padding(10)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
        } else {
            Button(firstTime ? tr("Choisir une app…", "Choose an App…") : tr("Choisir une app VPN…", "Choose a VPN App…"), action: pick).controlSize(.large)
        }
    }

    private func pick() {
        if let url = VPNApp.pick() { choice = .app(url) }
    }
}
