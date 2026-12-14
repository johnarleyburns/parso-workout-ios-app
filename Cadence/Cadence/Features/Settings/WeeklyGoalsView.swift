import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// User-owned weekly targets. The same preference object drives Home, Progress,
/// the Watch summary and the coach planner, so changing a goal here updates
/// every surface without a second source of truth.
struct WeeklyGoalsView: View {
    @Environment(AppSettings.self) private var settingsObject
    @Environment(\.dismiss) private var dismiss

    private let defaults = CoachSchedulePreferences.default

    var body: some View {
        List {
            Section {
                Text("Choose which muscle groups carry a weekly target and how many credited sets each one needs. The total strength target is the group count times the per-muscle goal.")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Stepper(value: setGoalBinding, in: 1...30) {
                    HStack {
                        Text("Target sets per muscle group")
                        Spacer()
                        Text("\(settingsObject.coachSchedulePreferences.weeklySetsPerMuscleGoal)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityIdentifier("goals.setsPerMuscle")

                HStack {
                    Text("Weekly strength target")
                    Spacer()
                    Text("\(Int(settingsObject.coachSchedulePreferences.weeklyStrengthTarget)) sets")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .accessibilityIdentifier("goals.strengthTarget")
            } header: {
                Text("Strength")
            } footer: {
                Text("Credited sets use the app's direct = 1, indirect = 0.5 accounting.")
            }

            Section {
                ForEach(MuscleGroup.canonicalOrder) { group in
                    Button {
                        toggle(group)
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(group.displayName)
                                    .foregroundStyle(.primary)
                                Text(group.scientificName)
                                    .font(CadenceType.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: isTracked(group)
                                  ? "checkmark.circle.fill" : "circle")
                                .font(CadenceType.title)
                                .foregroundStyle(isTracked(group) ? Color.accentColor : .secondary)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("goals.muscle.\(group.rawValue)")
                    .accessibilityLabel("\(group.displayName), \(isTracked(group) ? "targeted" : "not targeted")")
                }
            } header: {
                Text("Muscle groups")
            } footer: {
                Text("\(settingsObject.coachSchedulePreferences.trackedMuscleGroups.count) of \(MuscleGroup.allCases.count) targeted. All are on by default.")
            }

            Section {
                Stepper(value: moderateBinding, in: 30...900, step: 30) {
                    HStack {
                        Text("Moderate minutes")
                        Spacer()
                        Text("\(settingsObject.coachSchedulePreferences.weeklyModerateCardioGoalMinutes)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityIdentifier("goals.cardioModerate")

                Stepper(value: vigorousBinding, in: 15...450, step: 15) {
                    HStack {
                        Text("Vigorous minutes")
                        Spacer()
                        Text("\(settingsObject.coachSchedulePreferences.weeklyVigorousCardioGoalMinutes)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityIdentifier("goals.cardioVigorous")
            } header: {
                Text("Cardio")
            } footer: {
                Text("Vigorous minutes count double. 150 vigorous is equivalent to 300 moderate.")
            }

            Section {
                Stepper(value: yogaBinding, in: 30...600, step: 10) {
                    HStack {
                        Text("Yoga minutes")
                        Spacer()
                        Text("\(settingsObject.coachSchedulePreferences.weeklyYogaGoalMinutes)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityIdentifier("goals.yogaMinutes")
            } header: {
                Text("Yoga")
            } footer: {
                Text("Yoga minutes are tracked separately from strength and cardio.")
            }

            Section {
                Button("Reset to defaults", role: .destructive) {
                    settingsObject.coachSchedulePreferences = defaults
                }
                .accessibilityIdentifier("goals.reset")
            }
        }
        .navigationTitle("Weekly Goals")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() }
                    .accessibilityIdentifier("goals.done")
            }
        }
        .cadenceSheetChrome()
        .accessibilityIdentifier("goals")
    }

    private func isTracked(_ group: MuscleGroup) -> Bool {
        settingsObject.coachSchedulePreferences.trackedMuscleGroups.contains(group)
    }

    private func toggle(_ group: MuscleGroup) {
        var prefs = settingsObject.coachSchedulePreferences
        if prefs.trackedMuscleGroups.contains(group) {
            // Keep at least one target; an empty selection would be migrated
            // back to all groups on the next launch.
            guard prefs.trackedMuscleGroups.count > 1 else { return }
            prefs.trackedMuscleGroups.remove(group)
        } else {
            prefs.trackedMuscleGroups.insert(group)
        }
        settingsObject.coachSchedulePreferences = prefs
    }

    private var yogaBinding: Binding<Int> {
        Binding(
            get: { settingsObject.coachSchedulePreferences.weeklyYogaGoalMinutes },
            set: { newValue in
                var prefs = settingsObject.coachSchedulePreferences
                prefs.weeklyYogaGoalMinutes = newValue
                settingsObject.coachSchedulePreferences = prefs
            })
    }

    private var setGoalBinding: Binding<Int> {
        Binding(
            get: { settingsObject.coachSchedulePreferences.weeklySetsPerMuscleGoal },
            set: { newValue in
                var prefs = settingsObject.coachSchedulePreferences
                prefs.weeklySetsPerMuscleGoal = newValue
                settingsObject.coachSchedulePreferences = prefs
            })
    }

    private var moderateBinding: Binding<Int> {
        Binding(
            get: { settingsObject.coachSchedulePreferences.weeklyModerateCardioGoalMinutes },
            set: { newValue in
                var prefs = settingsObject.coachSchedulePreferences
                prefs.weeklyModerateCardioGoalMinutes = newValue
                prefs.weeklyVigorousCardioGoalMinutes = max(15, newValue / 2)
                settingsObject.coachSchedulePreferences = prefs
            })
    }

    private var vigorousBinding: Binding<Int> {
        Binding(
            get: { settingsObject.coachSchedulePreferences.weeklyVigorousCardioGoalMinutes },
            set: { newValue in
                var prefs = settingsObject.coachSchedulePreferences
                prefs.weeklyVigorousCardioGoalMinutes = newValue
                prefs.weeklyModerateCardioGoalMinutes = min(900, newValue * 2)
                settingsObject.coachSchedulePreferences = prefs
            })
    }
}
