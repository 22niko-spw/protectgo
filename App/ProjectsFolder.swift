import AppKit
import SwiftUI

/// The folder read by the backup check. Read again on every use, so that a new choice applies without restarting.
struct ProjectsFolder {
    private static let key = "projectsFolder"
    static let standard = SharedState.realHome.appendingPathComponent("Projets")

    var defaults = UserDefaults.standard

    /// A chosen folder that was removed stays chosen: the report must say that it cannot be read.
    var url: URL { defaults.string(forKey: Self.key).map { URL(fileURLWithPath: $0) } ?? Self.standard }

    func select(_ url: URL) { defaults.set(url.path, forKey: Self.key) }

    static func display(_ url: URL) -> String {
        let home = SharedState.realHome.path
        return url.path == home ? "~" : url.path.hasPrefix(home + "/") ? "~" + url.path.dropFirst(home.count) : url.path
    }

    /// nil when the panel is cancelled.
    @MainActor static func pick(from current: URL) -> URL? {
        let panel = NSOpenPanel()
        panel.message = tr("Choisis le dossier qui contient tes projets.", "Choose the folder that holds your projects.")
        panel.prompt = tr("Choisir", "Choose")
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.directoryURL = current
        return panel.runModal() == .OK ? panel.url : nil
    }
}

struct ProjectsRow: View {
    @Binding var folder: URL

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "folder.fill").font(.title3).frame(width: 32).foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Dossier de projets", "Projects folder")).fontWeight(.semibold)
                Text(ProjectsFolder.display(folder)).font(.callout).foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.middle).help(folder.path)
            }
            Spacer()
            Button(tr("Changer…", "Change…")) { if let url = ProjectsFolder.pick(from: folder) { folder = url } }
                .accessibilityLabel(tr("Changer de dossier de projets", "Change the projects folder"))
        }
        .padding(10)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }
}
