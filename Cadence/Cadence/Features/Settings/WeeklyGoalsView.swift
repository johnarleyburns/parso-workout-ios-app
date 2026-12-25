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
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                Stepper(value: setGoalBinding, in: 1...30) {
                    valueRow("Target sets per muscle group",
                             value: String(localized: "\(settingsObject.coachSchedulePreferences.weeklySetsPerMuscleGoal) sets"))
                }
                .accessibilityIdentifier("goals.setsPerMuscle")
                .frame(minHeight: CadenceTheme.rowMinHeight)

                HStack {
                    Text("Weekly strength target")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Spacer(minLength: 8)
                    Text("\(Int(settingsObject.coachSchedulePreferences.weeklyStrengthTarget)) sets")
                        .cadenceFont(.bodySemibold)
                        .monospacedDigit()
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                .frame(minHeight: CadenceTheme.rowMinHeight)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("goals.strengthTarget")
            } header: {
                CadenceSectionHeader("Strength")
            } footer: {
                Text("Credited sets use the app's direct = 1, indirect = 0.5 accounting.")
            }

            Section {
                ForEach(MuscleGroup.canonicalOrder) { group in
                    Button {
                        toggle(group)
                    } label: {
                        HStack(spacing: CadenceTheme.rowGap) {
                            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                                Text(group.displayName)
                                    .cadenceFont(.body)
                                    .foregroundStyle(CadenceTheme.textPrimary)
                                Text(group.scientificName)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                            }
                            Spacer(minLength: 8)
                            Image(systemName: isTracked(group)
                                  ? "checkmark.circle.fill" : "circle")
                                .cadenceFont(.title)
                                .foregroundStyle(isTracked(group)
                                                 ? CadenceTheme.accentText
                                                 : CadenceTheme.textSecondary)
                        }
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("goals.muscle.\(group.rawValue)")
                    .accessibilityLabel("\(group.displayName), \(isTracked(group) ? "targeted" : "not targeted")")
                }
            } header: {
                CadenceSectionHeader("Muscle groups")
            } footer: {
                Text("\(settingsObject.coachSchedulePreferences.trackedMuscleGroups.count) of \(MuscleGroup.allCases.count) targeted. All are on by default.")
            }

            Section {
                Stepper(value: moderateBinding, in: 30...900, step: 30) {
                    valueRow("Moderate minutes",
                             value: String(localized: "\(settingsObject.coachSchedulePreferences.weeklyModerateCardioGoalMinutes) min"))
                }
                .accessibilityIdentifier("goals.cardioModerate")
                .frame(minHeight: CadenceTheme.rowMinHeight)

                Stepper(value: vigorousBinding, in: 15...450, step: 15) {
                    valueRow("Vigorous minutes",
                             value: String(localized: "\(settingsObject.coachSchedulePreferences.weeklyVigorousCardioGoalMinutes) min"))
                }
                .accessibilityIdentifier("goals.cardioVigorous")
                .frame(minHeight: CadenceTheme.rowMinHeight)
            } header: {
                CadenceSectionHeader("Cardio")
            } footer: {
                Text("Vigorous minutes count double. 150 vigorous is equivalent to 300 moderate.")
            }

            Section {
                Stepper(value: yogaBinding, in: 30...600, step: 10) {
                    valueRow("Yoga minutes",
                             value: String(localized: "\(settingsObject.coachSchedulePreferences.weeklyYogaGoalMinutes) min"))
                }
                .accessibilityIdentifier("goals.yogaMinutes")
                .frame(minHeight: CadenceTheme.rowMinHeight)
            } header: {
                CadenceSectionHeader("Yoga")
            } footer: {
                Text("Yoga minutes are tracked separately from strength and cardio.")
            }

            Section {
                Button("Reset to defaults", role: .destructive) {
                    settingsObject.coachSchedulePreferences = defaults
                }
                .buttonStyle(CadenceSecondaryButtonStyle(tint: CadenceTheme.destructive))
                .accessibilityIdentifier("goals.reset")
            }
        }
        .listStyle(.insetGrouped)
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

    private func valueRow(_ title: LocalizedStringKey, value: String) -> some View {
        HStack {
            Text(title)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textPrimary)
            Spacer(minLength: 8)
            Text(verbatim: value)
                .cadenceFont(.bodySemibold)
                .monospacedDigit()
                .foregroundStyle(CadenceTheme.textSecondary)
        }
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
