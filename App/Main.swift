import AppKit
import SwiftUI

@main
enum Main {
    @MainActor static let delegate = AppDelegate()

    @MainActor static func main() {
        // Read-only modes, to check the app without changing the Mac.
        if CommandLine.arguments.contains("--audit") {
            for check in Audit.all() {
                print("[\(check.level)] \(check.title): \(check.detail)")
                if let fix = check.fix { print("    → \(fix)") }
            }
            return
        }
        if CommandLine.arguments.contains("--self-test") {
            Task { @MainActor in await SelfTest.runAll() }
            RunLoop.main.run()
        }
        if let index = CommandLine.arguments.firstIndex(of: "--watch"), index + 1 < CommandLine.arguments.count,
           let pid = pid_t(CommandLine.arguments[index + 1]) {
            Watchdog.watch(pid)
        }
        let app = NSApplication.shared
        app.delegate = delegate
        app.run()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu(), item = NSMenuItem(), submenu = NSMenu()
        submenu.addItem(withTitle: tr("Fermer la fenêtre", "Close Window"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        submenu.addItem(withTitle: tr("Quitter ProtectGo", "Quit ProtectGo"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.submenu = submenu
        menu.addItem(item)
        NSApp.mainMenu = menu
        Notifier.shared.start()
        showWindow()
        Watchdog.start()
        TravelMode.shared.start()
    }

    func showWindow() {
        if window == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: ContentView()))
            window.title = "ProtectGo"
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.setContentSize(NSSize(width: 520, height: 600))
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) { TravelMode.shared.willQuit() }

    /// Stay alive while protected, so that the control follows the real firewall state.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !TravelMode.shared.active && TravelMode.shared.busy == nil
    }
}
