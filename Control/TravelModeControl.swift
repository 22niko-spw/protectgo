import AppIntents
import SwiftUI
import WidgetKit

@main
struct ProtectGoControls: WidgetBundle {
    var body: some Widget { TravelModeControl() }
}

struct TravelModeControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: SharedState.controlKind, provider: Provider()) { state in
            ControlWidgetToggle("ProtectGo", isOn: state == .protected, action: SetTravelModeIntent()) { isOn in
                Label(isOn ? tr("Entrées bloquées", "Incoming blocked") : state == .unverified ? tr("Non vérifié", "Unverified") : tr("Désactivé", "Off"),
                      systemImage: isOn ? "lock.shield.fill" : "shield.slash")
            }
        }
        .displayName("ProtectGo")
        .description("Blocks incoming connections on public Wi-Fi.")
    }

    struct Provider: ControlValueProvider {
        let previewValue = Protection.off
        func currentValue() async throws -> Protection { SharedState.read() }
    }
}
