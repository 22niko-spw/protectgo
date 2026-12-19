import AppIntents

/// Runs in the app process (openAppWhenRun), because the sandboxed extension cannot change the firewall.
struct SetTravelModeIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Activer ou désactiver le mode voyage"
    static let openAppWhenRun = true

    @Parameter(title: "Actif")
    var value: Bool

    @MainActor
    func perform() async throws -> some IntentResult {
        #if MODE_VOYAGE_APP
        // Return at once: the password prompt can outlast the time allowed to an intent.
        let target = value
        Task { @MainActor in await TravelMode.shared.set(target) }
        #endif
        return .result()
    }
}
