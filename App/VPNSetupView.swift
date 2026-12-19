import SwiftUI

/// Shown on first launch, then from the gear button.
struct VPNSetupView: View {
    /// What is selected on screen. Nothing is saved before "Continuer" or "Enregistrer".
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
                Text(firstTime ? "Quel VPN utilises-tu ?" : "Réglages").font(.title2.bold())
                Text(firstTime ? "ProtectGo l'ouvrira à chaque activation. Tu pourras en changer avec l'engrenage."
                     : "Les changements s'appliquent sans redémarrer.")
                    .foregroundStyle(.secondary)
            }
            VStack(spacing: 10) {
                appRow
                if case .app(let url) = choice, !VPNApp.looksLikeVPN(url) {
                    Label("\(VPNApp.name(url)) ne ressemble pas à un VPN. Vérifie ton choix.", systemImage: "exclamationmark.triangle.fill")
                        .font(.callout).foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Toggle("Je n'utilise pas de VPN", isOn: Binding(
                    get: { choice == .none },
                    set: { choice = $0 ? .none : .undecided }))
                if choice == .none {
                    Text("Le pare-feu te protégera quand même, mais ton trafic passera directement par le réseau wifi.")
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
                if !firstTime { Button("Annuler", action: cancel).keyboardShortcut(.cancelAction) }
                if let status { Text(status).font(.caption).foregroundStyle(.secondary) }
                Spacer()
                Button(firstTime ? "Continuer" : "Enregistrer") {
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
                    if !firstTime { Text("Ton VPN").font(.callout).foregroundStyle(.secondary) }
                }
                Spacer()
                Button("Changer…", action: pick)
            }
            .padding(10)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
        } else {
            Button(firstTime ? "Choisir une app…" : "Choisir une app VPN…", action: pick).controlSize(.large)
        }
    }

    private func pick() {
        if let url = VPNApp.pick() { choice = .app(url) }
    }
}
