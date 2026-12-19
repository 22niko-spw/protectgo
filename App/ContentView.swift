import SwiftUI

struct ContentView: View {
    @ObservedObject var mode = TravelMode.shared
    @State private var vpnName = VPNApp().name

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Image(systemName: mode.active ? "lock.shield.fill" : "shield.slash")
                    .font(.system(size: 34))
                    .foregroundStyle(mode.active ? .green : .secondary)
                    .frame(width: 44)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(mode.active ? "ProtectGo activé" : "ProtectGo désactivé").font(.title2.bold())
                    Text(mode.busy ?? mode.message ?? (mode.active
                        ? "Les connexions entrantes non essentielles sont bloquées."
                        : "À activer avant de rejoindre un wifi public."))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if mode.busy != nil { ProgressView().controlSize(.small) }
            }
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(mode.checks) { check in row(check) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Text("VPN à ouvrir")
                Menu(vpnName ?? "Aucun") {
                    Button("Choisir une app…") { if VPNApp().choose() { vpnChanged() } }
                    Button("Aucun") { VPNApp().select(nil); vpnChanged() }
                }
                .fixedSize()
                .accessibilityLabel("VPN à ouvrir : \(vpnName ?? "aucun")")
                Spacer()
            }
            .disabled(mode.busy != nil)
            HStack {
                Button("Actualiser") { Task { await mode.refresh() } }
                if let date = mode.reportDate {
                    Text("Bilan complet à \(date.formatted(date: .omitted, time: .shortened)). Pare-feu, VPN et ports suivis en continu.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(mode.active ? "Désactiver" : "Activer") { Task { await mode.set(!mode.active) } }
                    .keyboardShortcut(.defaultAction)
            }
            .disabled(mode.busy != nil)
        }
        .padding(20)
        .frame(minWidth: 480, minHeight: 460)
    }

    private func vpnChanged() {
        vpnName = VPNApp().name
        Task { await mode.poll() }
    }

    private func row(_ check: Check) -> some View {
        HStack(alignment: .top, spacing: 10) {
            switch check.level {
            case .ok: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityLabel("Bon")
            case .warning: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).accessibilityLabel("À vérifier")
            case .danger: Image(systemName: "xmark.octagon.fill").foregroundStyle(.red).accessibilityLabel("À corriger")
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(check.title).fontWeight(.semibold)
                Text(check.detail).foregroundStyle(.secondary).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
