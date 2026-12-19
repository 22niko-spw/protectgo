import SwiftUI

struct ContentView: View {
    @ObservedObject var mode = TravelMode.shared
    @State var choosingVPN = !VPNApp().isConfigured

    var body: some View {
        Group {
            if choosingVPN { setup } else { report }
        }
        .frame(minWidth: 480, minHeight: 460)
        .onChange(of: choosingVPN) { mode.recheckAlerts() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in mode.recheckAlerts() }
    }

    private var setup: some View {
        let vpn = VPNApp(), firstTime = !vpn.isConfigured
        return VPNSetupView(choice: vpn.selected.map { .app($0) } ?? (firstTime ? .undecided : .none), folder: ProjectsFolder().url,
                            firstTime: firstTime, status: mode.busy ?? mode.message,
                            cancel: { choosingVPN = false }) { url, folder in
            let folderChanged = folder.path != ProjectsFolder().url.path
            if folderChanged { ProjectsFolder().select(folder) }
            vpn.select(url)
            choosingVPN = false
            Task {
                // A click in Control Center can turn protection on before any VPN was chosen.
                if firstTime, mode.active { await mode.openVPN() }
                // Projects are only read by the full report.
                if folderChanged { await mode.refresh() } else { await mode.poll() }
            }
        }
    }

    private var report: some View {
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
                Button { choosingVPN = true } label: { Image(systemName: "gearshape").font(.title3) }
                    .buttonStyle(.borderless)
                    .help("Réglages")
                    .accessibilityLabel("Réglages")
                    .disabled(mode.busy != nil)
            }
            if mode.active, mode.alertsRefused {
                Text("Alertes VPN bloquées : autorise-les avec l'engrenage.")
                    .font(.callout).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(mode.checks) { check in row(check) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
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
