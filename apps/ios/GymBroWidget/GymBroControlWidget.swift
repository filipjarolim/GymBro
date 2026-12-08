import AppIntents
import SwiftUI
import WidgetKit

struct GymBroControlWidget: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.gymbro.control.logSet") {
            ControlWidgetButton(action: LogBilateralSetIntent()) {
                Label("Log Set", systemImage: "plus.circle.fill")
            }
        }
        .displayName("Log Bilateral Set")
        .description("Log a set on your current exercise.")
    }
}
