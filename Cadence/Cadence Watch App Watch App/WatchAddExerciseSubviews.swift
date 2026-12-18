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
    var showsTitle: Bool = true

    @State private var showingMusclePicker = false

    private var primaryTitle: String {
        attribution.primary.first?.displayName ?? "—"
    }

    var body: some View {
        Group {
            if showsTitle {
                formContent.watchScreenTitle("Custom")
            } else {
                formContent
            }
        }
        .sheet(isPresented: $showingMusclePicker) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        muscleSection(title: "Primary Muscles", role: .primary, idPrefix: "primaryMuscleGroup")
                        muscleSection(title: "Secondary Muscles", role: .secondary, idPrefix: "secondaryMuscleGroup")
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                }
                .background(WatchTone.canvas.ignoresSafeArea())
                .watchScreenTitle("Muscle groups", showsBack: true, trailing: {
                    Button("Done") { showingMusclePicker = false }
                })
            }
        }
    }

    private var formContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    TextField("Exercise name", text: $name, prompt: Text("Exercise name"))
                        .watchBodySemibold()
                        .foregroundStyle(WatchTone.primary)
                        .accessibilityIdentifier("watchCustom.name")
                    Text("Exercise name")
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))

                Button {
                    WatchHaptics.tap()
                    showingMusclePicker = true
                } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(primaryTitle)
                            .watchBodySemibold()
                            .foregroundStyle(attribution.hasPrimaryMuscle ? WatchTone.primary : WatchTone.secondary)
                        Text("Primary muscle")
                            .watchCaption()
                            .foregroundStyle(WatchTone.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchCustom.primaryMuscle")

                if let feedback {
                    Text(feedback)
                        .watchCaptionBold()
                        .foregroundStyle(.orange)
                        .accessibilityIdentifier("watchAddExercise.feedback")
                }

                Button(action: onCreate) {
                    Text("Save").frame(maxWidth: .infinity)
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
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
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
            .watchCaptionBold()
            .foregroundStyle(.secondary)

        WatchFlowLayout(spacing: 6) {
            ForEach(WatchCustomExerciseMuscleAttribution.availableGroups) { group in
                let selected = attribution.contains(group, as: role)
                Button {
                    WatchHaptics.tap()
                    attribution.toggle(group, as: role)
                } label: {
                    Text(group.displayName)
                        .watchCaptionBold()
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

/// Exercise confirmation screen (Cladiron Watch v4 screen 009): photo,
/// equipment/muscle subtitle, Show details, then scroll to Add.
struct WatchAddExercisePreview: View {
    let entry: ExerciseCatalogEntry
    let feedback: String?
    @Binding var showingDetail: Bool
    let onBack: () -> Void
    let onAdd: () -> Void
    var showsInlineHeader: Bool = true
    @Environment(\.modelContext) private var context

    private var subtitle: String {
        WatchExerciseSubtitlePresenter.text(for: entry)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                if showsInlineHeader { header }
                heroPhoto
                VStack(spacing: 2) {
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .watchBodySemibold()
                            .foregroundStyle(WatchTone.accent)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                    }
                    Button {
                        WatchHaptics.tap()
                        withAnimation(.easeOut(duration: 0.18)) { showingDetail.toggle() }
                    } label: {
                        HStack(spacing: 3) {
                            Text(WatchAddExercisePresentation.detailToggleTitle(isExpanded: showingDetail))
                            if !showingDetail {
                                Image(systemName: "chevron.right")
                                    .watchCaptionSemibold()
                            }
                        }
                        .watchBodySemibold()
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .center)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(WatchAddExercisePresentation.detailToggleTitle(isExpanded: showingDetail))
                    .accessibilityIdentifier("watchAddExercise.showDetail")
                }
                if let feedback {
                    Text(feedback)
                        .watchCaptionBold()
                        .foregroundStyle(.orange)
                        .accessibilityIdentifier("watchAddExercise.feedback")
                }
                if showingDetail,
                   let exercise = ExerciseCatalogSnapshot.exercise(id: entry.id, in: context) {
                    WatchExerciseDetailContent(exercise: exercise)
                }
                Button(action: onAdd) {
                    Label("Add", systemImage: "plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .accessibilityIdentifier("watchAddExercise.previewAdd")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
    }

    @ViewBuilder
    private var heroPhoto: some View {
        if let image = WatchExerciseImageLoader.image(named: entry.imageName, position: 0) {
            Image(decorative: image, scale: 1, orientation: .up)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .frame(height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(WatchTone.surface)
                .frame(height: 108)
                .overlay {
                    Image(systemName: "figure.strengthtraining.traditional")
                        .watchTitle()
                        .foregroundStyle(WatchTone.secondary)
                }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 4) {
            Button {
                WatchHaptics.tap()
                showingDetail = false
                onBack()
            } label: {
                Image(systemName: "chevron.left")
                    .watchCaptionSemibold()
                    .frame(minWidth: 44,
                           minHeight: WatchAddExercisePresentation.minimumTouchHeight,
                           alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(WatchTone.primary)
            .accessibilityLabel(WatchAddExercisePresentation.backAccessibilityLabel)
            .accessibilityIdentifier("watchAddExercise.previewChevron")
            Text(entry.name.localizedExerciseName)
                .watchBodySemibold()
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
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
