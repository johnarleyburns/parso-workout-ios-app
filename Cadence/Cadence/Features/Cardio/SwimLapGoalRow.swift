import SwiftUI
import CadenceWorkoutFeatures

/// How the swim recorder was opened.
enum SwimEntry {
    /// Straight from the activity list: its own page is the start page.
    case setup
    /// From a coach suggestion, which is always a steady swim.
    case coach
    /// The cardio start page already asked everything, so it goes to Get Ready.
    case ready
}

/// Pool laps to aim for, on the start page itself and remembered for next time.
struct SwimLapGoalRow: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        Stepper(value: $settings.swimTargetLaps, in: 1...200) {
            HStack(spacing: CadenceTheme.rowGap) {
                Text("Target laps")
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text("\(settings.swimTargetLaps)").monospacedDigit()
            }
            .frame(minHeight: CadenceTheme.rowMinHeight)
        }
        .accessibilityIdentifier("swim.targetLaps")
    }
}
