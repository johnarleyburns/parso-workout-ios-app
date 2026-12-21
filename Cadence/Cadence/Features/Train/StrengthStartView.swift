import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Strength start (SPEC §4.4 `Empty`): a modal flow with a dismiss chevron,
/// TODAY'S WORKOUT hero (the Today hero's strength source), and routine-first
/// rows. Empty workout starts a real empty session that opens Add exercise;
/// Search exercises opens a multi-exercise plan editor and never starts a
/// session by itself.
struct StrengthStartView: View {
    let todayWorkout: StrengthStartTodayWorkout?
    let onStartToday: (StrengthStartTodayWorkout) -> Void
    let onStartPlan: (WorkoutPlan?, [Int]?) -> Void
    let onStartEditable: (EditablePlan) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var path = NavigationPath()

    private enum Route: Hashable {
        case routines
        case previous
        case searchExercises
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    if let todayWorkout {
                        heroCard(todayWorkout)
                    }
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
                case .searchExercises:
                    WorkoutPlanEditor(
                        plan: .empty(warmup: settings.warmupMinutes,
                                     cooldown: settings.cooldownMinutes),
                        startWithExercisePicker: true) { plan in
                            onStartEditable(plan)
                        }
                }
            }
        }
        .accessibilityIdentifier("strength.start")
    }

    private func heroCard(_ workout: StrengthStartTodayWorkout) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TODAY’S WORKOUT")
                .textCase(.uppercase)
                .tracking(CadenceTheme.sectionLabelTracking)
                .cadenceFont(.sectionLabel)
                .foregroundStyle(CadenceTheme.strength)
                .accessibilityIdentifier("strength.start.heroLabel")
            Text(verbatim: workout.title)
                .cadenceFont(.title)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("strength.start.heroTitle")
            Text(verbatim: workout.detail)
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("strength.start.heroDetail")
            CadencePrimaryButton(title: "Start", tint: CadenceTheme.strength) {
                Haptics.selection()
                onStartToday(workout)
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
            rowButton(title: "Strength routines",
                      identifier: "strength.start.routines") {
                path.append(Route.routines)
            }
            Divider()
            rowButton(title: "Empty workout",
                      identifier: "strength.start.empty") {
                onStartPlan(nil, nil)
            }
            Divider()
            rowButton(title: "Repeat last workout",
                      identifier: "strength.start.repeat") {
                path.append(Route.previous)
            }
            Divider()
            rowButton(title: "Search exercises",
                      identifier: "strength.start.search") {
                path.append(Route.searchExercises)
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
}
