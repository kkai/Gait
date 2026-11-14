import AppIntents
import SwiftUI
import WidgetKit

/// A Control Center (and Lock Screen, and Action button) control that opens
/// the app into a guided walk. It runs `StartWalkIntent` with its default, the
/// 30-minute interval walk; the app picks the request up through
/// `WalkIntentBridge`.
struct StartWalkControl: ControlWidget {

    /// One kind per app, so the two apps' controls never share an identity.
    static var kind: String {
        #if GAITPRO
        "de.kaikunze.Gait-Pro.StartWalk"
        #else
        "de.kaikunze.Gait.StartWalk"
        #endif
    }

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: StartWalkIntent()) {
                Label("Guided Walk", systemImage: "figure.walk")
            }
        }
        .displayName("Guided Walk")
        .description("Opens the app and starts a guided walk.")
    }
}
