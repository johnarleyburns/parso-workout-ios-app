import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Strength start (SPEC §4.4 `Empty`): a modal flow with a dismiss chevron,
/// a Start-with hero, and rows for Repeat last workout, Strength routines and
/// Search exercises. Everything reuses the existing start, routine editor,
/// previous-workout and exercise picker surfaces.
struct StrengthStartView: View {
    let suggestedExerciseName: String
    let setsPerExercise: Int
    let onStartPlan: (WorkoutPlan?, [Int]?) -> Void
    let onStartEditable: (EditablePlan) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var path = NavigationPath()
    @State private var searchPresented = false

    private enum Route: Hashable {
        case routines
        case previous
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    heroCard
                    rowsCard
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(CadenceTheme.background.ignoresSafeArea())
            .navigationTitle("Strength")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceCircleButton(systemImage: "chevron.down",
                                        label: "Close",
                                        accessibilityIdentifier: "strength.start.close") {
                        dismiss()
                    }
                }
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .routines:
                    QuickLiftRoutineView(embedded: true,
                                         onStart: onStartPlan,
                                         onStartEditable: onStartEditable)
                case .previous:
                    PreviousWorkoutsView(onEditorStart: onStartEditable)
                }
            }
            .sheet(isPresented: $searchPresented) {
                ExercisePickerView(action: .use,
                                   autoFocusSearch: true,
                                   directPick: true) { exercise in
                    searchPresented = false
                    startSingle(exercise.name)
                }
            }
        }
        .accessibilityIdentifier("strength.start")
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Start with")
                .textCase(.uppercase)
                .tracking(CadenceTheme.sectionLabelTracking)
                .cadenceFont(.sectionLabel)
                .foregroundStyle(CadenceTheme.strength)
                .accessibilityIdentifier("strength.start.heroLabel")
            Text(verbatim: suggestedExerciseName.localizedExerciseName)
                .cadenceFont(.title)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("strength.start.heroExercise")
            CadencePrimaryButton(title: "Start", tint: CadenceTheme.strength) {
                startSingle(suggestedExerciseName)
            }
            .accessibilityIdentifier("strength.start.go")
        }
        .padding(CadenceTheme.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CadenceTheme.accentSoft,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.heroRadius,
                                         style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("strength.start.hero")
    }

    private var rowsCard: some View {
        VStack(spacing: 0) {
            rowButton(title: "Repeat last workout",
                      identifier: "strength.start.repeat") {
                path.append(Route.previous)
            }
            Divider()
            rowButton(title: "Strength routines",
                      identifier: "strength.start.routines") {
                path.append(Route.routines)
            }
            Divider()
            rowButton(title: "Search exercises",
                      identifier: "strength.start.search") {
                searchPresented = true
            }
        }
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
        .accessibilityIdentifier("strength.start.rows")
    }

    private func rowButton(title: LocalizedStringKey,
                           identifier: String,
                           action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack(spacing: CadenceTheme.rowGap) {
                Text(title)
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private func startSingle(_ name: String) {
        let plan = RedesignStrengthStartPresenter.singleExercisePlan(
            name: name,
            sets: setsPerExercise,
            reps: WorkoutRepScheme.fallback.first ?? 8)
        Haptics.selection()
        onStartPlan(plan, nil)
    }
}
