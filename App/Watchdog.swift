import AppKit
import WidgetKit

/// A second process that outlives a crash of the app, only to withdraw the claim shown in Control Center.
/// It exits with the app and installs nothing permanent.
enum Watchdog {
    static func start() {
        guard let executable = Bundle.main.executableURL else { return }
        let process = Process()
        process.executableURL = executable
        process.arguments = ["--watch", String(getpid())]
        try? process.run()
    }

    static func watch(_ pid: pid_t) -> Never {
        let source = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: .main)
        source.setEventHandler { withdraw(pid) }
        source.resume()
        // The app may have died before the source was set up.
        if kill(pid, 0) != 0 { withdraw(pid) }
        withExtendedLifetime(source) { dispatchMain() }
    }

    private static func withdraw(_ pid: pid_t) {
        // After a quick relaunch, the new instance is the one that knows.
        let relaunched = NSRunningApplication.runningApplications(withBundleIdentifier: "com.niko.modevoyage")
            .contains { $0.processIdentifier != pid && $0.processIdentifier != getpid() && !$0.isTerminated }
        guard !relaunched, SharedState.read() == .protected else { exit(0) }
        try? SharedState.write(.unverified)
        ControlCenter.shared.reloadControls(ofKind: SharedState.controlKind)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { exit(0) }
    }
}
