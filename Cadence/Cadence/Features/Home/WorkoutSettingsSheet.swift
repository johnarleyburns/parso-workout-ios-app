import SwiftUI

struct WorkoutSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var warmupMinutes: Int
    @Binding var cooldownMinutes: Int
    @Binding var restSeconds: Int
    @Binding var autoStartRest: Bool
    @Binding var preWorkoutCountdown: Int
    @Binding var autoEndOnIdle: Bool
    @Binding var idleTimeoutMinutes: Int
    @Binding var plateRounding: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper("Warm-up: \(warmupMinutes) min", value: $warmupMinutes, in: 0...30)
                        .accessibilityIdentifier("editor.warmup")
                    Stepper("Cool-down: \(cooldownMinutes) min", value: $cooldownMinutes, in: 0...30)
                        .accessibilityIdentifier("editor.cooldown")
                } header: {
                    CadenceSectionHeader("Warm-up and cool-down")
                }
                Section {
                    Stepper("Rest timer: \(restSeconds)s",
                            value: $restSeconds, in: 15...600, step: 15)
                        .accessibilityIdentifier("editor.restSeconds")
                    Toggle("Auto-start rest timer", isOn: $autoStartRest)
                        .accessibilityIdentifier("editor.autoRest")
                    Stepper("Get-ready countdown: \(preWorkoutCountdown)s",
                            value: $preWorkoutCountdown, in: 0...60, step: 5)
                        .accessibilityIdentifier("editor.countdown")
                } header: {
                    CadenceSectionHeader("Workout flow")
                }
                Section {
                    Toggle("Round weights to nearest plate", isOn: $plateRounding)
                        .accessibilityIdentifier("editor.plateRounding")
                } header: {
                    CadenceSectionHeader("Loading")
                }
                Section {
                    Toggle("Automatically end inactive strength workout", isOn: $autoEndOnIdle)
                        .accessibilityIdentifier("editor.autoEndOnIdle")
                    Stepper("End after \(idleTimeoutMinutes) min inactive",
                            value: $idleTimeoutMinutes, in: 2...30)
                        .disabled(!autoEndOnIdle)
                        .accessibilityIdentifier("editor.idleTimeout")
                } header: {
                    CadenceSectionHeader("Inactivity")
                } footer: {
                    Text("A strength workout with no logged sets or edits ends at the inactivity deadline. Cardio, interval, swim, and monitoring sessions are not affected.")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Workout Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() }
                }
            }
        }
        .accessibilityIdentifier("editor.settingsSheet")
    }
}
