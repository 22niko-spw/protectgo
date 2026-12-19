import Foundation

struct Supabase {
    typealias Docker = (_ args: [String], _ timeout: TimeInterval) -> CommandResult

    private static let label = "com.supabase.cli.project"

    /// Docker Desktop's own binary and its local engine: a CLI found inside a project is never executed,
    /// and a remote Docker context is never touched.
    var docker: Docker = { args, timeout in
        run("/Applications/Docker.app/Contents/Resources/bin/docker", ["--context", "desktop-linux"] + args, timeout: timeout)
    }

    /// pgrep exits with 1 only when nothing matches: any other code means we do not know.
    var engineRunning: () -> Bool = {
        run("/usr/bin/pgrep", ["-f", "com.docker.backend|OrbStack|colima|limactl|podman|rancher"]).status != 1
    }

    enum Status: Equatable {
        case engineStopped, unknown
        case running([String])
    }

    func status() -> Status {
        let listing = docker(["ps", "--filter", "label=\(Self.label)", "--format", "{{.Label \"\(Self.label)\"}}"], 10)
        if listing.ok { return .running(Array(Set(listing.output.split(separator: "\n").map(String.init))).sorted()) }
        return engineRunning() ? .unknown : .engineStopped
    }

    private func describe(_ status: Status) -> Check {
        switch status {
        case .engineStopped: return Check(.ok, "Supabase", "Docker est arrêté")
        case .unknown: return Check(.warning, "Supabase", "Impossible à vérifier : Docker ne répond pas")
        case .running(let projects) where projects.isEmpty: return Check(.ok, "Supabase", "Aucun Supabase local en cours")
        case .running(let projects): return Check(.warning, "Supabase", "En cours : \(projects.joined(separator: ", "))")
        }
    }

    func check() -> Check { describe(status()) }

    /// Same effect as "supabase stop": containers are stopped and removed, volumes are never touched (no "rm -v").
    func stopAll() -> Check {
        let before = status()
        guard case .running(let projects) = before, !projects.isEmpty else { return describe(before) }
        let listing = docker(["ps", "-q", "--filter", "label=\(Self.label)"], 10)
        let ids = listing.output.split(separator: "\n").map(String.init)
        if listing.ok, !ids.isEmpty, docker(["stop"] + ids, 120).ok { _ = docker(["rm"] + ids, 60) }
        let after = status()
        return after == .running([])
            ? Check(.ok, "Supabase", "Arrêtés, données conservées : \(projects.joined(separator: ", "))")
            : describe(after)
    }
}
