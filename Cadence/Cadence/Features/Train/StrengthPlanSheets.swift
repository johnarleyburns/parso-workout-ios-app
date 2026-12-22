import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Plan checklist sheet (SPEC §4.6 `Plan` / `PlanEdit`): status rows, Edit mode
/// with red minus → Remove and reorder via the existing `RoutineReorderRow`,
/// Add exercise, Finish workout, Continue, and the "…" menu holding Volume
/// Summary and Workout details.
struct StrengthPlanSheet: View {
    let sessionTitle: String
    var elapsedSubtitle: String? = nil
    let rows: [StrengthPlanRow]
    let exercisesByID: [UUID: Exercise]
    let hasWorkoutDetails: Bool
    @Binding var isEditing: Bool
    let onSelect: (UUID) -> Void
    let onMove: (UUID, Int) -> Void
    let onRemoveRequest: (UUID) -> Void
    let onAddExercise: () -> Void
    let onFinish: () -> Void
    let onClose: () -> Void
    let onVolumeSummary: () -> Void
    let onWorkoutDetails: () -> Void
    var coachSays: AnyView? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pendingRemoveID: UUID? = nil

    var body: some View {
        StrengthSheetChrome {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    CadenceCircleButton(systemImage: "chevron.down",
                                        label: "Close plan",
                                        accessibilityIdentifier: "strength.plan.close",
                                        action: onClose)
                    Spacer()
                    Menu {
                        Button {
                            onVolumeSummary()
                        } label: {
                            Label("Volume Summary", systemImage: "chart.bar.xaxis")
                        }
                        .accessibilityIdentifier("strength.plan.volumeSummary")
                        if hasWorkoutDetails {
                            Button {
                                onWorkoutDetails()
                            } label: {
                                Label("Workout details", systemImage: "info.circle")
                            }
                            .accessibilityIdentifier("strength.plan.workoutDetails")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .frame(minWidth: CadenceTheme.hitTarget,
                                   minHeight: CadenceTheme.hitTarget)
                    }
                    .buttonStyle(.plain)
                    .cadenceStableMenu()
                    .accessibilityLabel("Plan options")
                    .accessibilityIdentifier("strength.plan.menu")
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.15)) {
                            isEditing.toggle()
                            pendingRemoveID = nil
                        }
                    } label: {
                        Text(isEditing ? LocalizedStringKey("Done") : LocalizedStringKey("Edit"))
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.strength)
                            .frame(minHeight: CadenceTheme.hitTarget)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("strength.plan.edit")
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: sessionTitle)
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let elapsedSubtitle, !elapsedSubtitle.isEmpty {
                        Text(verbatim: elapsedSubtitle)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        card {
                            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                                if isEditing {
                                    RoutineReorderRow(
                                        canMoveUp: index > 0,
                                        canMoveDown: index < rows.count - 1,
                                        moveUpIdentifier: "strength.plan.moveUp.\(row.id.uuidString)",
                                        moveDownIdentifier: "strength.plan.moveDown.\(row.id.uuidString)",
                                        onMoveUp: { onMove(row.id, -1) },
                                        onMoveDown: { onMove(row.id, 1) }) {
                                            editRow(row)
                                        }
                                        .padding(.horizontal, CadenceTheme.cardInset)
                                        .frame(minHeight: CadenceTheme.rowMinHeight)
                                } else {
                                    Button {
                                        onSelect(row.id)
                                    } label: {
                                        rowContent(row)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("strength.plan.row.\(row.id.uuidString)")
                                }
                                Divider()
                            }
                            Button(action: onAddExercise) {
                                HStack(spacing: 10) {
                                    Image(systemName: "plus")
                                        .cadenceFont(.bodySemibold)
                                        .accessibilityHidden(true)
                                    Text("Add exercise")
                                        .cadenceFont(.bodyMedium)
                                    Spacer(minLength: 0)
                                }
                                .foregroundStyle(CadenceTheme.strength)
                                .padding(.horizontal, CadenceTheme.cardInset)
                                .frame(minHeight: CadenceTheme.rowMinHeight)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("strength.plan.addExercise")
                            Divider()
                            Button(action: onFinish) {
                                HStack {
                                    Text("Finish workout")
                                        .cadenceFont(.bodyMedium)
                                        .foregroundStyle(CadenceTheme.destructive)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, CadenceTheme.cardInset)
                                .frame(minHeight: CadenceTheme.rowMinHeight)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("strength.plan.finish")
                        }
                        if let coachSays {
                            coachSays
                        }
                        Spacer(minLength: 24)
                    }
                }
                if !isEditing {
                    Button(action: onClose) {
                        Text("Continue").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(CadencePrimaryButtonStyle(
                        tint: CadenceTheme.strength,
                        minHeight: CGFloat(CadenceTheme.primaryButtonHeight),
                        labelFont: CadenceType.primaryAction))
                    .accessibilityIdentifier("strength.plan.continue")
                }
            }
            .frame(maxHeight: .infinity)
        }
        .accessibilityIdentifier("strength.plan.sheet")
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
    }

    private func rowContent(_ row: StrengthPlanRow) -> some View {
        HStack(spacing: 12) {
            statusIcon(row.status)
            if let exercise = exercisesByID[row.id] {
                ExerciseThumbnail(
                    imageName: exercise.imageName
                        ?? ExerciseLibrary.template(matching: exercise.name)?.imageName,
                    exerciseID: exercise.id,
                    customPhotoCount: exercise.customPhotoData.count,
                    compact: true,
                    slotID: "strength.plan.row",
                    accessibilityIdentifierSuffix: exercise.id.uuidString)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: row.name)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: statusText(row.status))
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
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

    private func editRow(_ row: StrengthPlanRow) -> some View {
        HStack(spacing: 10) {
            Button {
                pendingRemoveID = pendingRemoveID == row.id ? nil : row.id
            } label: {
                Image(systemName: "minus.circle.fill")
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.destructive)
                    .frame(minWidth: CadenceTheme.hitTarget,
                           minHeight: CadenceTheme.hitTarget)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(row.name)")
            .accessibilityIdentifier("strength.plan.minus.\(row.id.uuidString)")
            Text(verbatim: row.name)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if pendingRemoveID == row.id {
                Button {
                    pendingRemoveID = nil
                    onRemoveRequest(row.id)
                } label: {
                    Text("Remove")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(minHeight: CadenceTheme.hitTarget)
                        .background(CadenceTheme.destructive, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("strength.plan.remove.\(row.id.uuidString)")
            }
        }
    }

    @ViewBuilder
    private func statusIcon(_ status: StrengthPlanRow.Status) -> some View {
        switch status {
        case .done:
            Image(systemName: "checkmark.circle.fill")
                .cadenceFont(.title)
                .foregroundStyle(CadenceTheme.strength)
                .accessibilityLabel("Done")
        case .current:
            ZStack {
                Circle().stroke(CadenceTheme.strength, lineWidth: 2)
                Circle().fill(CadenceTheme.strength).padding(5)
            }
            .frame(minWidth: 28, minHeight: 28)
            .accessibilityLabel(Text(verbatim: statusText(status)))
        case .planned:
            Circle()
                .stroke(CadenceTheme.textSecondary, lineWidth: 1.5)
                .frame(minWidth: 28, minHeight: 28)
                .accessibilityHidden(true)
        }
    }

    private func statusText(_ status: StrengthPlanRow.Status) -> String {
        switch status {
        case .done:
            return String(localized: "Done")
        case .current(let set, let total):
            return String(localized: "Set \(set) of \(total)")
        case .planned(let total):
            return String(localized: "\(total) sets")
        }
    }
}

