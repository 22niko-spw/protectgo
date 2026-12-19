import Foundation

enum Supabase {
    private static let docker = "/usr/local/bin/docker"
    private static let label = "com.supabase.cli.project"

    /// nil when Docker does not answer, which means no container is running.
    static func runningProjects() -> [String]? {
        let result = run(docker, ["ps", "--filter", "label=\(label)", "--format", "{{.Label \"\(label)\"}}"])
        guard result.ok else { return nil }
        return Array(Set(result.output.split(separator: "\n").map(String.init))).sorted()
    }

    /// The native binary, not the node_modules/.bin wrapper, which needs node in PATH.
    private static func cli() -> String? {
        let fm = FileManager.default
        let projects = SharedState.realHome.appendingPathComponent("Projets")
        let local = ((try? fm.contentsOfDirectory(atPath: projects.path)) ?? []).sorted().map {
            projects.appendingPathComponent("\($0)/node_modules/@supabase/cli-darwin-arm64/bin/supabase").path
        }
        return (["/opt/homebrew/bin/supabase", "/usr/local/bin/supabase"] + local).first(where: fm.isExecutableFile)
    }

    /// "supabase stop" keeps the data unless --no-backup is passed, so it never is.
    static func stopAll() -> Check {
        guard let projects = runningProjects(), !projects.isEmpty else {
            return Check(.ok, "Supabase", "Aucun Supabase local en cours")
        }
        guard let cli = cli() else {
            return Check(.warning, "Supabase", "CLI introuvable, encore en cours : \(projects.joined(separator: ", "))")
        }
        for project in projects { _ = run(cli, ["stop", "--project-id", project], timeout: 120) }
        let left = runningProjects() ?? []
        return left.isEmpty
            ? Check(.ok, "Supabase", "Arrêtés, données conservées : \(projects.joined(separator: ", "))")
            : Check(.warning, "Supabase", "Encore en cours : \(left.joined(separator: ", "))")
    }

    static func check() -> Check {
        let projects = runningProjects() ?? []
        return projects.isEmpty
            ? Check(.ok, "Supabase", "Aucun Supabase local en cours")
            : Check(.warning, "Supabase", "En cours : \(projects.joined(separator: ", "))")
    }
}
