import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Local-only diagnostic surface for Coach says. It reports whether Apple's
/// on-device model is available and what the last request did, without logging
/// workout content, identifiers, or prompts.
struct CoachSaysStatusView: View {
    @MainActor private var diagnostics: CoachSaysDiagnostics { CoachSaysDiagnostics.shared }

    var body: some View {
        List {
            Section("On-device model") {
                Text(diagnostics.availability)
                    .accessibilityIdentifier("coachSays.status.availability")
            }
            Section("Last request") {
                Text(diagnostics.last)
                    .accessibilityIdentifier("coachSays.status.last")
            }
            Section {
                Text("Coach says runs only on Apple's on-device Foundation Models. Workout facts stay on this iPhone; nothing is sent to a developer server.")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Coach says status")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { diagnostics.refreshAvailability() }
        .accessibilityIdentifier("coachSays.status")
    }
}
