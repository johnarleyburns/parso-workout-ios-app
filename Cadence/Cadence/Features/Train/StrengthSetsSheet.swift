import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// One exercise's per-set list (SPEC §4.6 `Sets`): completed/pending set rows,
/// Add set, Swap exercise, Remove exercise, and Continue.
struct StrengthSetsSheet: View {
    let exercise: Exercise?
    let context: SessionRenderModel.ExerciseContext?
    let unit: MeasurementUnitPreference
    let repScheme: [Int]
    let onRepSchemeChange: ([Int]) -> Void
    let onTapSet: (UUID) -> Void
    let onAddSet: () -> Void
    let onSwap: () -> Void
    let onRemove: () -> Void
    let onBack: () -> Void
    let onContinue: () -> Void

    private var workingSets: [SessionRenderModel.SetDisplay] {
        (context?.sets ?? []).filter { !$0.isWarmup && $0.isOwnerSet }
    }

    private var pendingSets: [SessionRenderModel.PendingSetDisplay] {
        (context?.pendingSets ?? []).filter { $0.performerID == nil && $0.kind != .warmup }
    }

    private var mainMuscle: String? {
        guard let exercise else { return nil }
        let direct = exercise.directMuscles.isEmpty
            ? MuscleGroup.canonicalize(exercise.primaryMuscles) : exercise.directMuscles
        return MuscleGroup.sorted(direct).first?.displayName
    }

    var body: some View {
        StrengthSheetChrome {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    CadenceCircleButton(systemImage: "chevron.left",
                                        label: "Back to plan",
                                        accessibilityIdentifier: "strength.sets.back",
                                        action: onBack)
                    Spacer()
                }
                HStack(alignment: .center, spacing: 12) {
                    if let exercise {
                        ExerciseThumbnail(
                            imageName: exercise.imageName
                                ?? ExerciseLibrary.template(matching: exercise.name)?.imageName,
                            exerciseID: exercise.id,
                            customPhotoCount: exercise.customPhotoData.count,
                            compact: true,
                            slotID: "strength.sets.header",
                            accessibilityIdentifierSuffix: exercise.id.uuidString)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: exercise?.name.localizedExerciseName ?? "")
                            .cadenceFont(.title)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let mainMuscle {
                            Text(verbatim: mainMuscle)
                                .cadenceFont(.captionSemibold)
                                .foregroundStyle(CadenceTheme.strength)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(CadenceTheme.strength.opacity(0.16), in: Capsule())
                        }
                    }
                    Spacer(minLength: 0)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        card {
                            ForEach(Array(workingSets.enumerated()), id: \.offset) { _, set in
                                Button {
                                    onTapSet(set.setID)
                                } label: {
                                    setRow(icon: .done, text: setLine(set))
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("strength.sets.row.done")
                                Divider()
                            }
                            ForEach(Array(pendingSets.enumerated()), id: \.offset) { index, pending in
                                setRow(icon: index == 0 ? .current : .planned,
                                       text: pendingLine(pending))
                                Divider()
                            }
                            Button(action: onAddSet) {
                                HStack(spacing: 10) {
                                    Image(systemName: "plus")
                                        .cadenceFont(.bodySemibold)
                                        .accessibilityHidden(true)
                                    Text("Add set").cadenceFont(.bodyMedium)
                                    Spacer(minLength: 0)
                                }
                                .foregroundStyle(CadenceTheme.strength)
                                .padding(.horizontal, CadenceTheme.cardInset)
                                .frame(minHeight: CadenceTheme.rowMinHeight)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("strength.sets.addSet")
                        }
                        card {
                            Button(action: onSwap) {
                                HStack {
                                    Text("Swap exercise").cadenceFont(.body)
                                        .foregroundStyle(CadenceTheme.textPrimary)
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
                            .accessibilityIdentifier("strength.sets.swap")
                            Divider()
                            Button(action: onRemove) {
                                HStack {
                                    Text("Remove exercise")
                                        .cadenceFont(.body)
                                        .foregroundStyle(CadenceTheme.destructive)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, CadenceTheme.cardInset)
                                .frame(minHeight: CadenceTheme.rowMinHeight)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("strength.sets.remove")
                        }
                        SessionRepSchemeSection(scheme: repScheme,
                                                onChange: onRepSchemeChange)
                            .padding(.horizontal, CadenceTheme.cardInset)
                            .frame(minHeight: CadenceTheme.rowMinHeight)
                            .background(CadenceTheme.card,
                                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                             style: .continuous))
                            .accessibilityIdentifier("strength.sets.repScheme")
                        Spacer(minLength: 24)
                    }
                }
                Button(action: onContinue) {
                    Text("Continue").frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle(
                    tint: CadenceTheme.strength,
                    minHeight: CGFloat(CadenceTheme.primaryButtonHeight),
                    labelFont: CadenceType.primaryAction))
                .accessibilityIdentifier("strength.sets.continue")
            }
            .frame(maxHeight: .infinity)
        }
        .accessibilityIdentifier("strength.sets.sheet")
    }

    private enum SetIcon { case done, current, planned }

    private func setRow(icon: SetIcon, text: String) -> some View {
        HStack(spacing: 12) {
            switch icon {
            case .done:
                Image(systemName: "checkmark.circle.fill")
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.strength)
                    .accessibilityHidden(true)
            case .current:
                ZStack {
                    Circle().stroke(CadenceTheme.strength, lineWidth: 2)
                    Circle().fill(CadenceTheme.strength).padding(5)
                }
                .frame(minWidth: 28, minHeight: 28)
                .accessibilityHidden(true)
            case .planned:
                Circle()
                    .stroke(CadenceTheme.textSecondary, lineWidth: 1.5)
                    .frame(minWidth: 28, minHeight: 28)
                    .accessibilityHidden(true)
            }
            Text(verbatim: text)
                .cadenceFont(.bodySemiboldMonospaced)
                .foregroundStyle(CadenceTheme.textPrimary)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(statusLabel(icon)): \(text)"))
    }

    private func statusLabel(_ icon: SetIcon) -> String {
        switch icon {
        case .done: return String(localized: "Done")
        case .current: return String(localized: "Current set")
        case .planned: return String(localized: "Planned set")
        }
    }

    private func setLine(_ set: SessionRenderModel.SetDisplay) -> String {
        let load = set.usesBodyweight && set.weight <= 0
            ? "BW" : Format.weightValueQuarter(set.weight, unit: unit)
        return "\(load) × \(set.reps)"
    }

    private func pendingLine(_ pending: SessionRenderModel.PendingSetDisplay) -> String {
        let load: String
        if let kg = pending.targetWeightKg {
            load = Format.weightValueQuarter(kg, unit: unit)
        } else {
            load = "—"
        }
        return "\(load) × \(pending.targetReps)"
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
    }
}
