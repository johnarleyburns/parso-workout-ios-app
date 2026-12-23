import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

enum StrengthOptionsAction: Hashable {
    case swapExercise
    case addSet
    case removeExercise
    case addExercise
    case restTimer
    case setType(SetKind)
    case minimizeWorkout
    case partners
    case heartRate
    case restrictEquipment
    case startCoolDown
    case finishWorkout
    case saveHealth
    case workoutSettings
    case pause
    case toggleShowEffort
    case routineDetails
    case repScheme
}

/// The redesigned workout options sheet (SPEC §4.6 `More`): exercise,
/// session/options, and destructive Finish groups. Every legacy overflow item
/// stays reachable; Volume Summary and Workout details live under Plan's "…"
/// and Delete workout lives under Finish.
struct StrengthOptionsSheet: View {
    let exerciseName: String
    let currentKind: SetKind
    let restSeconds: Int
    let healthSaved: Bool
    let hasSets: Bool
    let isPaused: Bool
    private let initialShowsEffort: Bool
    let heartRateValue: String
    let repScheme: [Int]
    let onSelect: (StrengthOptionsAction) -> Void
    @State private var showsEffort: Bool

    init(exerciseName: String,
         currentKind: SetKind,
         restSeconds: Int,
         healthSaved: Bool,
         hasSets: Bool,
         isPaused: Bool,
         showsEffort: Bool,
         heartRateValue: String,
         repScheme: [Int] = [],
         onSelect: @escaping (StrengthOptionsAction) -> Void) {
        self.exerciseName = exerciseName
        self.currentKind = currentKind
        self.restSeconds = restSeconds
        self.healthSaved = healthSaved
        self.hasSets = hasSets
        self.isPaused = isPaused
        self.initialShowsEffort = showsEffort
        self.heartRateValue = heartRateValue
        self.repScheme = repScheme
        self.onSelect = onSelect
        _showsEffort = State(initialValue: showsEffort)
    }

    var body: some View {
        StrengthSheetChrome(title: exerciseName) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    card {
                        optionRow("Swap exercise", identifier: "strength.options.swap") {
                            onSelect(.swapExercise)
                        }
                        divider
                        optionRow("Add set", identifier: "strength.options.addSet") {
                            onSelect(.addSet)
                        }
                        divider
                        destructiveRow("Remove exercise", identifier: "strength.options.removeExercise") {
                            onSelect(.removeExercise)
                        }
                    }
                    card {
                        optionRow("Add exercise", identifier: "strength.options.addExercise") {
                            onSelect(.addExercise)
                        }
                        divider
                        optionRow("Exercise List", identifier: "strength.options.exerciseList") {
                            onSelect(.routineDetails)
                        }
                        divider
                        valueRow("Rep Scheme", value: repSchemeSummary,
                                 identifier: "strength.options.repScheme") {
                            onSelect(.repScheme)
                        }
                        divider
                        valueRow("Rest timer", value: Format.clock(restSeconds),
                                 identifier: "strength.options.restTimer") {
                            onSelect(.restTimer)
                        }
                        divider
                        Menu {
                            ForEach([SetKind.working, .warmup, .drop], id: \.self) { kind in
                                Button {
                                    onSelect(.setType(kind))
                                } label: {
                                    if kind == currentKind {
                                        Label(kind.displayName, systemImage: "checkmark")
                                    } else {
                                        Text(kind.displayName)
                                    }
                                }
                            }
                        } label: {
                            rowContent("Set type", value: currentKind.displayName, chevron: true)
                        }
                        .buttonStyle(.plain)
                        .cadenceStableMenu()
                        .accessibilityIdentifier("strength.options.setType")
                    }
                    card {
                        optionRow("Minimize workout", identifier: "strength.options.minimize") {
                            onSelect(.minimizeWorkout)
                        }
                        divider
                        optionRow("Partners", identifier: "strength.options.partners") {
                            onSelect(.partners)
                        }
                        divider
                        valueRow("Heart rate", value: heartRateValue,
                                 identifier: "strength.options.heartRate") {
                            onSelect(.heartRate)
                        }
                        divider
                        optionRow("Restrict equipment", identifier: "strength.options.restrictEquipment") {
                            onSelect(.restrictEquipment)
                        }
                        divider
                        checkRow("Show RPE/RIR", isOn: showsEffort,
                                 identifier: "strength.options.showEffort") {
                            showsEffort.toggle()
                            onSelect(.toggleShowEffort)
                        }
                        divider
                        optionRow("Workout settings", identifier: "strength.options.workoutSettings") {
                            onSelect(.workoutSettings)
                        }
                        divider
                        optionRow(isPaused ? "Resume workout" : "Pause workout",
                                  identifier: "strength.options.pause") {
                            onSelect(.pause)
                        }
                        divider
                        optionRow(healthSaved ? "Saved to Apple Health" : "Save to Apple Health",
                                  identifier: "session.saveHealth") {
                            onSelect(.saveHealth)
                        }
                        .disabled(!hasSets)
                        divider
                        optionRow("Start cool-down", identifier: "session.startCoolDown") {
                            onSelect(.startCoolDown)
                        }
                    }
                    Button {
                        onSelect(.finishWorkout)
                    } label: {
                        Text("Finish workout")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.destructive)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: CadenceTheme.rowMinHeight)
                            .background(CadenceTheme.card,
                                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                             style: .continuous))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("workout.end")
                }
                .padding(.bottom, 8)
            }
        }
        .accessibilityIdentifier("strength.options.sheet")
        .onAppear { showsEffort = initialShowsEffort }
    }

    private var repSchemeSummary: String {
        let scheme = repScheme.isEmpty ? WorkoutRepScheme.fallback : repScheme
        return scheme.map(String.init).joined(separator: "-")
    }

    private var divider: some View {
        Divider().overlay(CadenceTheme.separator)
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
    }

    private func optionRow(_ title: LocalizedStringKey, identifier: String,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            rowContent(title, value: nil, chevron: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private func destructiveRow(_ title: LocalizedStringKey, identifier: String,
                                action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.destructive)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private func valueRow(_ title: LocalizedStringKey, value: String, identifier: String,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            rowContent(title, value: value, chevron: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private func checkRow(_ title: LocalizedStringKey, isOn: Bool, identifier: String,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer(minLength: 8)
                if isOn {
                    Image(systemName: "checkmark")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func rowContent(_ title: LocalizedStringKey, value: String?, chevron: Bool) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textPrimary)
            Spacer(minLength: 8)
            if let value {
                Text(verbatim: value)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .contentShape(Rectangle())
    }
}
