import AppIntents
import SwiftUI
import WidgetKit

@main
struct ModeVoyageControls: WidgetBundle {
    var body: some Widget { TravelModeControl() }
}

struct TravelModeControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: SharedState.controlKind, provider: Provider()) { state in
            ControlWidgetToggle("Mode voyage", isOn: state == .protected, action: SetTravelModeIntent()) { isOn in
                Label(isOn ? "Entrées bloquées" : state == .unverified ? "Non vérifié" : "Désactivé",
                      systemImage: isOn ? "lock.shield.fill" : "shield.slash")
            }
        }
        .displayName("Mode voyage")
        .description("Bloque les connexions entrantes sur un wifi public.")
    }

    struct Provider: ControlValueProvider {
        let previewValue = Protection.off
        func currentValue() async throws -> Protection { SharedState.read() }
    }
}
