import AppKit
import UserNotifications

/// Decides when a VPN problem deserves a notification: once per problem, and only while protection is on.
struct VPNAlert {
    enum Action: Equatable { case none, notify(title: String), clear }

    /// Time to join the network, pass its login page and connect the VPN.
    static let timeToConnect: TimeInterval = 60
    /// A problem must outlive one check: a VPN that changes server is not a lost VPN.
    static let timeToRecover: TimeInterval = 5

    private var connected = false
    private var since: Date?
    private var notified = false
    private var urgent = false
    /// A protection that was lost must be checked again soon, not at the next regular check.
    var needsRecheck: Bool { since != nil && urgent && !notified }

    /// `expected` is false when the user said that they do not use a VPN: then only a VPN seen working can be missed.
    mutating func update(_ check: Check, active: Bool, expected: Bool, now: Date) -> Action {
        guard active else { return reset() }
        if check.level == .ok {
            let action = reset()
            connected = true
            return action
        }
        // Nothing leaves the Mac without a connection. The countdown starts again with the next network.
        if check.detail == Audit.offline {
            since = nil
            return .none
        }
        let bypassed = check.level == .danger
        guard expected || connected || bypassed else { return .none }
        let start = since ?? now
        since = start
        urgent = connected || bypassed
        guard !notified, now.timeIntervalSince(start) >= (urgent ? Self.timeToRecover : Self.timeToConnect) else { return .none }
        notified = true
        return .notify(title: bypassed ? tr("Ce réseau contourne ton VPN", "This network bypasses your VPN")
                            : connected ? tr("Ton VPN ne te protège plus", "Your VPN no longer protects you") : tr("Ton VPN ne te protège pas encore", "Your VPN does not protect you yet"))
    }

    private mutating func reset() -> Action {
        let action: Action = notified ? .clear : .none
        self = VPNAlert()
        return action
    }
}

/// The macOS side of the alert. Notifications stay on this Mac.
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()
    private static let id = "vpn"
    enum Status { case undecided, refused, allowed }

    func start() { UNUserNotificationCenter.current().delegate = self }

    /// macOS asks the user only the first time. false when alerts would not be seen.
    func authorize() async -> Bool {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        return await status() == .allowed
    }

    func status() async -> Status {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return Self.status(settings.authorizationStatus, style: settings.alertStyle)
    }

    /// Allowed without banners is not enough: nobody would see the alert in time.
    static func status(_ authorization: UNAuthorizationStatus, style: UNAlertStyle) -> Status {
        if authorization == .notDetermined { return .undecided }
        return authorization == .authorized && style != .none ? .allowed : .refused
    }

    static func openSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=com.niko.protectgo")!)
    }

    func show(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.id, content: content, trigger: nil))
    }

    func clear() { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.id]) }

    /// Without this, macOS hides the notification while the app is in front.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        DispatchQueue.main.async {
            MainActor.assumeIsolated { (NSApp.delegate as? AppDelegate)?.showWindow() }
            completionHandler()
        }
    }
}
