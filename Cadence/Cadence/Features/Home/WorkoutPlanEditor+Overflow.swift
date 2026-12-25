import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The plan screen keeps the exercise list front and centre. Everything that
/// used to sit above it (partners, rep structure, rationale) and the settings
/// gear live behind the trailing overflow menu instead.
extension WorkoutPlanEditor {
    @ViewBuilder
    var planOverflowMenu: some View {
        Button { suggestExercise() } label: {
            Label("Add Exercise", systemImage: "plus")
        }
        .accessibilityIdentifier("editor.addExercise")
        Button { equipmentRestrictionsPresented = true } label: {
            Label("Restrict Equipment", systemImage: "checklist")
        }
        .accessibilityIdentifier("editor.restrictEquipment")
        Button { settingsPresented = true } label: {
            Label("Workout settings", systemImage: "gearshape")
        }
        .accessibilityIdentifier("editor.showSettings")
        Button { partnersPresented = true } label: {
            Label("Training Partners", systemImage: "person.2")
        }
        .accessibilityIdentifier("editor.showPartners")
        Button { repsPresented = true } label: {
            Label("Reps", systemImage: "ruler")
        }
        .accessibilityIdentifier("editor.showRepStructure")
        if plan.recommendationRationale != nil {
            Button { whyPresented = true } label: {
                Label("Why this workout", systemImage: "questionmark.circle")
            }
            .accessibilityIdentifier("editor.showRationale")
        }
    }

    @ViewBuilder
    var planPartnersSheet: some View {
        NavigationStack {
            ScrollView {
                WorkoutPlanPartnerSection(partnerIDs: $plan.partnerIDs,
                                          allPeople: allPeople,
                                          onRosterChanged: resolvePartnerPlans)
                    .padding(CGFloat(LayoutMetrics.pagePadding))
            }
            .navigationTitle("Training Partners")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { partnersPresented = false }
                }
            }
        }
    }

    @ViewBuilder
    var planRepsSheet: some View {
        NavigationStack {
            ScrollView {
                workoutRepStructureControls
                    .padding(CGFloat(LayoutMetrics.pagePadding))
            }
            .navigationTitle("Reps")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { repsPresented = false }
                }
            }
        }
    }

    @ViewBuilder
    var planWhySheet: some View {
        NavigationStack {
            ScrollView {
                if let rationale = plan.recommendationRationale {
                    RecommendationRationaleContent(rationale: rationale)
                        .workoutPlanCard()
                        .padding(CGFloat(LayoutMetrics.pagePadding))
                }
            }
            .navigationTitle("Why this workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { whyPresented = false }
                }
            }
        }
    }

    @ViewBuilder
    func planExerciseDetailSheet(_ exercise: Exercise) -> some View {
        let rowID = plan.exercises.first {
            $0.name.caseInsensitiveCompare(exercise.name) == .orderedSame
        }?.id
        NavigationStack {
            ExerciseDetailView(
                exercise: exercise,
                actionTitle: String(localized: "Swap"),
                actionSystemImage: "arrow.left.arrow.right",
                onAddToWorkout: {
                    detailExercise = nil
                    guard let rowID else { return }
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(260))
                        guard !Task.isCancelled else { return }
                        exercisePickerIntent = .swap(rowID)
                    }
                })
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { detailExercise = nil }
                    }
                }
        }
    }
}

struct PlanEquipmentRestrictionPresentation: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var toast: Bool

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented, onDismiss: { toast = true }) {
                NavigationStack {
                    EquipmentRestrictionsView(onDone: {
                        isPresented = false
                        toast = true
                    })
                }
            }
            .equipmentRestrictionToast(isPresented: $toast)
    }
}
