import Foundation

/// What the Control Center extension may claim. Anything stale or unreadable is "unverified", never "protected".
enum Protection: String {
    case protected, off, unverified

    /// The app confirms the state every 10 s. Past this age, nobody is watching the firewall any more.
    static let maxAge: TimeInterval = 90

    static func resolve(stored: String?, age: TimeInterval?) -> Protection {
        guard let stored, let state = Protection(rawValue: stored), let age else { return .unverified }
        if state == .protected, age > maxAge || age < -5 { return .unverified }
        return state
    }
}

/// State published by the app (not sandboxed) and read by the Control Center extension (sandboxed).
enum SharedState {
    // The identifiers keep the app's first name, "Mode voyage": changing them would lose the saved
    // firewall settings and the toggle already placed in Control Center.
    static let controlKind = "com.niko.modevoyage.control"

    /// The real home folder: NSHomeDirectory() points to the container in a sandboxed process.
    static var realHome: URL {
        if let dir = getpwuid(getuid())?.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir), isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    private static var file: URL {
        realHome.appendingPathComponent("Library/Application Support/ModeVoyage/state")
    }

    static func read() -> Protection {
        let modified = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date
        return .resolve(stored: try? String(contentsOf: file, encoding: .utf8),
                        age: modified.map { Date().timeIntervalSince($0) })
    }

    static func write(_ state: Protection) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try state.rawValue.write(to: file, atomically: true, encoding: .utf8)
    }
}
