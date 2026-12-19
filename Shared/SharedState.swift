import Foundation

/// State published by the app (not sandboxed) and read by the Control Center extension (sandboxed).
enum SharedState {
    static let controlKind = "com.niko.modevoyage.control"

    /// The real home folder: NSHomeDirectory() points to the container in a sandboxed process.
    static var realHome: URL {
        if let dir = getpwuid(getuid())?.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir), isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    private static var file: URL {
        realHome.appendingPathComponent("Library/Application Support/ModeVoyage/active")
    }

    static func read() -> Bool {
        (try? String(contentsOf: file, encoding: .utf8)) == "1"
    }

    static func write(_ active: Bool) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try (active ? "1" : "0").write(to: file, atomically: true, encoding: .utf8)
    }
}
