import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Create & Add form for a custom exercise (explicit creation, never implicit).
struct WatchCustomExerciseForm: View {
    @Binding var name: String
    @Binding var attribution: WatchCustomExerciseMuscleAttribution
    let feedback: String?
    let onCreate: () -> Void
    let onBack: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                TextField("Exercise name", text: $name)
                    .accessibilityIdentifier("watchCustom.name")

                muscleSection(title: "Primary Muscles", role: .primary, idPrefix: "primaryMuscleGroup")
                muscleSection(title: "Secondary Muscles", role: .secondary, idPrefix: "secondaryMuscleGroup")

                if let feedback {
                    Text(feedback)
                        .font(WatchType.captionBold)
                        .foregroundStyle(.orange)
                        .accessibilityIdentifier("watchAddExercise.feedback")
                }

                Button(action: onCreate) {
                    Label("Create & Add", systemImage: "plus.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !attribution.hasPrimaryMuscle)
                .accessibilityIdentifier("watchCustom.create")

                Button("Back") {
                    WatchHaptics.tap()
                    onBack()
                }
                .buttonStyle(WatchPillStyle(kind: .secondary))
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("watchCustom.back")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
    }
}

extension WatchCustomExerciseForm {
    @ViewBuilder
    fileprivate func muscleSection(title: LocalizedStringKey,
                                   role: WatchCustomExerciseMuscleAttribution.Role,
                                   idPrefix: String) -> some View {
        let roleName = role == .primary ? "primary" : "secondary"
        Text(title)
            .font(WatchType.captionBold)
            .foregroundStyle(.secondary)

        WatchFlowLayout(spacing: 6) {
            ForEach(WatchCustomExerciseMuscleAttribution.availableGroups) { group in
                let selected = attribution.contains(group, as: role)
                Button {
                    WatchHaptics.tap()
                    attribution.toggle(group, as: role)
                } label: {
                    Text(group.displayName)
                        .font(WatchType.captionBold)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 32)
                        .background(selected ? WatchTone.accent.opacity(0.32) : WatchTone.surface, in: Capsule())
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(group.displayName), \(roleName) \(selected ? "selected" : "not selected")")
                .accessibilityIdentifier("watchCustom.\(idPrefix).\(group.rawValue)")
            }
        }
    }
}

/// Exercise info screen: chevron + two-line title, Add, then a stable detail toggle.
struct WatchAddExercisePreview: View {
    let entry: ExerciseCatalogEntry
    let feedback: String?
    @Binding var showingDetail: Bool
    let onBack: () -> Void
    let onAdd: () -> Void
    @Environment(\.modelContext) private var context

    private var subtitle: String {
        WatchExerciseSubtitlePresenter.text(for: entry)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                header
                VStack(spacing: 2) {
                    WatchConceptTitleText(text: entry.name.localizedExerciseName)
                        .lineLimit(WatchAddExercisePresentation.exerciseNameMaxLines)
                        .frame(maxWidth: .infinity)
                    if !subtitle.isEmpty {
                        WatchConceptCaptionText(text: subtitle)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                    }
                }
                if let feedback {
                    Text(feedback)
                        .font(WatchType.captionBold)
                        .foregroundStyle(.orange)
                        .accessibilityIdentifier("watchAddExercise.feedback")
                }
                Button(action: onAdd) {
                    Label("Add", systemImage: "plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .accessibilityIdentifier("watchAddExercise.previewAdd")

                Button {
                    WatchHaptics.tap()
                    showingDetail.toggle()
                } label: {
                    Text(WatchAddExercisePresentation.detailToggleTitle(isExpanded: showingDetail))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(WatchPillStyle(kind: .secondary))
                .accessibilityLabel(WatchAddExercisePresentation.detailToggleTitle(isExpanded: showingDetail))
                .accessibilityIdentifier("watchAddExercise.showDetail")

                if showingDetail,
                   let exercise = ExerciseCatalogSnapshot.exercise(id: entry.id, in: context) {
                    WatchExerciseDetailContent(exercise: exercise)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 4) {
            Button {
                WatchHaptics.tap()
                showingDetail = false
                onBack()
            } label: {
                HStack(spacing: 2) {
                    Image(systemName: "chevron.left")
                    WatchConceptLabelText(text: "Find")
                }
                .frame(minWidth: WatchAddExercisePresentation.minimumTouchHeight,
                       minHeight: WatchAddExercisePresentation.minimumTouchHeight,
                       alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(WatchTone.primary)
            .accessibilityLabel(WatchAddExercisePresentation.backAccessibilityLabel)
            .accessibilityIdentifier("watchAddExercise.previewChevron")
            Spacer(minLength: 0)
        }
    }
}

/// Native Add/Cancel dialog plus the prominent outcome alert for Add Exercise.
struct WatchAddConfirmationModifier: ViewModifier {
    @Binding var confirmation: WatchAddConfirmation
    let onAdd: () -> Void
    let onViewWorkout: () -> Void
    let onRefresh: () -> Void

    private var outcomeTitle: String {
        switch confirmation.outcome {
        case .alreadyPresent: return String(localized: "Already in this workout")
        case .unavailable: return String(localized: "Exercise unavailable")
        case .saveFailed: return String(localized: "Couldn't save")
        case nil: return ""
        }
    }

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                "Add \(confirmation.pending?.name ?? "exercise")?",
                isPresented: Binding(
                    get: { confirmation.pending != nil },
                    set: { if !$0 { confirmation.cancel() } }
                ),
                titleVisibility: .visible,
                presenting: confirmation.pending
            ) { _ in
                Button("Add") { onAdd() }
                    .accessibilityIdentifier("watchAddExercise.confirm.add")
                Button("Cancel", role: .cancel) { confirmation.cancel() }
                    .accessibilityIdentifier("watchAddExercise.confirm.cancel")
            }
            .accessibilityIdentifier("watchAddExercise.confirm")
            .alert(
                outcomeTitle,
                isPresented: Binding(
                    get: { confirmation.outcome != nil },
                    set: { if !$0 { confirmation.dismissOutcome() } }
                ),
                presenting: confirmation.outcome
            ) { outcome in
                switch outcome {
                case .alreadyPresent:
                    Button("View workout") { confirmation.dismissOutcome(); onViewWorkout() }
                        .accessibilityIdentifier("watchAddExercise.viewWorkout")
                    Button("Choose another", role: .cancel) { confirmation.dismissOutcome() }
                case .unavailable:
                    Button("Refresh results") { onRefresh() }
                        .accessibilityIdentifier("watchAddExercise.refresh")
                    Button("Choose another", role: .cancel) { confirmation.dismissOutcome() }
                case .saveFailed:
                    Button("Try again") { confirmation.retry() }
                        .accessibilityIdentifier("watchAddExercise.retry")
                    Button("Cancel", role: .cancel) { confirmation.dismissOutcome() }
                }
            } message: { outcome in
                Text(outcome.message)
            }
    }
}

struct WatchAddExerciseSearchRow: Identifiable, Sendable {
    let id: UUID
    let name: String
    let displayName: String
    let subtitle: String
    let entry: ExerciseCatalogEntry
}
