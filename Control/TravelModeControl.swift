import AppIntents
import SwiftUI
import WidgetKit

@main
struct ModeVoyageControls: WidgetBundle {
    var body: some Widget { TravelModeControl() }
}

struct TravelModeControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: SharedState.controlKind, provider: Provider()) { active in
            ControlWidgetToggle("Mode voyage", isOn: active, action: SetTravelModeIntent()) { isOn in
                Label(isOn ? "Protégé" : "Désactivé", systemImage: isOn ? "lock.shield.fill" : "shield.slash")
            }
        }
        .displayName("Mode voyage")
        .description("Protège le Mac sur un wifi public.")
    }

    struct Provider: ControlValueProvider {
        let previewValue = false
        func currentValue() async throws -> Bool { SharedState.read() }
    }
}
