import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct CoachSchedulePreferencesView: View {
    @Environment(AppSettings.self) private var settingsObject

    var body: some View {
        @Bindable var settings = settingsObject
        Form {
            Section {
                Picker("Training goal", selection: $settings.trainingGoal) {
                    ForEach(TrainingGoal.allCases) { Text($0.displayName).tag($0) }
                }
                .accessibilityIdentifier("settings.coach.goal")

                Picker("Experience", selection: $settings.experienceLevel) {
                    ForEach(ExperienceLevel.allCases) { Text($0.displayName).tag($0) }
                }
                .accessibilityIdentifier("settings.coach.experience")

                Stepper(value: Binding(get: { settings.userAge ?? 40 },
                                       set: { settings.userAge = $0 }),
                        in: 13...100) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: CadenceTheme.rowGap) {
                            Text("Age")
                            Spacer(minLength: 0)
                            ageValue(settings.userAge)
                        }
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            Text("Age")
                            ageValue(settings.userAge)
                        }
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                }
                .accessibilityIdentifier("settings.coach.age")

            } header: {
                Text("Coach Settings")
            } footer: {
                Text("Your coach uses goal and experience to tailor insights.")
                    .foregroundStyle(CadenceTheme.textSecondary)
            }

            Section {
                VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: CadenceTheme.rowGap) {
                            Text("Working sets/exercise")
                            Spacer(minLength: 0)
                            Text("\(settings.coachSchedulePreferences.desiredSetsPerExercise)")
                                .cadenceFont(.bodySemibold)
                                .monospacedDigit()
                        }
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            Text("Working sets/exercise")
                            Text("\(settings.coachSchedulePreferences.desiredSetsPerExercise)")
                                .cadenceFont(.bodySemibold)
                                .monospacedDigit()
                        }
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                    Picker("Working sets/exercise", selection: Binding(get: {
                        settings.coachSchedulePreferences.desiredSetsPerExercise
                    }, set: { v in
                        settings.coachSchedulePreferences = settings.coachSchedulePreferences.withDesiredSetsPerExercise(v)
                    })) {
                        Text("3").tag(3)
                        Text("4").tag(4)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("settings.coach.desiredSets")
                }
                if let citation = CitationRegistry.citation(forId: "frequencyMeta") {
                    CitationLink(citation: citation, compact: true)
                }
            } header: {
                Text("Strength")
            }

            Section {
                Text("Cardio is tracked as weekly minutes, not days per week.")
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                CoachSourcesLink(citationIds: ["leeWeekendWarrior2022", "ekelundActivityMortality2016"])
            } header: {
                Text("Cardio")
            }
        }
        .scrollContentBackground(.hidden)
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle("Coach")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func ageValue(_ age: Int?) -> some View {
        Text(age.map(String.init) ?? "not set")
            .foregroundStyle(CadenceTheme.textSecondary)
            .monospacedDigit()
    }
}
