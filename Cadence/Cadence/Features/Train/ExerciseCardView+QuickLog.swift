import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

// One-tap check on every pending/suggested row (strength-flow v2 R1/R4).
// The row body still edits; the trailing 44 pt check logs the prefilled set.
extension ExerciseCardView {

    func quickLogPendingRow(_ pending: SessionRenderModel.PendingSetDisplay,
                            isGhost: Bool = false) -> some View {
        let isCurrentPending = isGhost || context.isCurrentPending(pending)
        let action = quickLogAction(pending)
        let displayNumber = context.workingSetNumber(for: pending)
        let performerID = pending.performerID
        let completedForPerformer = context.sets.filter {
            !$0.isWarmup && (performerID == nil
                ? $0.isOwnerSet
                : $0.performedBy?.personID == performerID)
        }.count
        let pendingForPerformer = context.pendingSets.filter {
            $0.performerID == performerID && $0.kind != .warmup
        }.count
        let label = SetRowAccessibility.pending(
            exercise: context.name, setNumber: displayNumber,
            planned: max(completedForPerformer + pendingForPerformer, displayNumber),
            reps: pending.targetReps, weight: targetWeightText(pending),
            performer: hasPartners ? pending.performerName : nil,
            isCurrent: isCurrentPending)

        return HStack(spacing: SetCol.gap) {
            Button { onTapPending(pending) } label: {
                HStack(spacing: SetCol.gap) {
                    if hasPartners {
                        HStack(spacing: 2) {
                            setNumberText(displayNumber, kind: pending.kind)
                            performerChipView(ref(for: pending))
                        }
                        .frame(width: SetCol.who, alignment: .center)
                    } else {
                        setIndexBadge(String(displayNumber),
                                      isWarmup: pending.kind == .warmup,
                                      isDrop: pending.kind == .drop)
                    }
                    HStack(spacing: 3) {
                        Text(targetWeightValueText(pending))
                            .lineLimit(1)
                        if isCurrentPending {
                            Image(systemName: "pencil")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(CadenceTheme.textTertiary)
                        }
                    }
                    .cadenceFont(.bodyMonospaced)
                    .foregroundStyle(isCurrentPending ? CadenceTheme.textPrimary : CadenceTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
                    .background(isCurrentPending ? Color.accentColor.opacity(0.08) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6))
                    HStack(spacing: 2) {
                        Text("\(pending.targetReps)")
                        if isCurrentPending {
                            Image(systemName: "pencil")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(CadenceTheme.textTertiary)
                        }
                    }
                    .cadenceFont(.bodyMonospaced)
                    .foregroundStyle(isCurrentPending ? CadenceTheme.textPrimary : CadenceTheme.textSecondary)
                    .frame(width: SetCol.reps)
                    .padding(.vertical, 3)
                    .background(isCurrentPending ? Color.accentColor.opacity(0.08) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6))
                    Text("—")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .frame(width: SetCol.rpe)
                        .accessibilityLabel("RPE")
                }
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label.label)
            .accessibilityHint(label.hint)
            .accessibilityIdentifier("set.pending.\(context.name).\(pending.setIndex + 1)")

            // Trailing square checkbox: blank until checked, then ONE tap logs
            // the prefilled set and the workout advances.
            Button {
                guard checkedPendingID == nil else { return }
                withAnimation(.easeOut(duration: 0.12)) { checkedPendingID = pending.id }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(160))
                    checkedPendingID = nil
                    switch action {
                    case .logNow: onQuickLog(pending)
                    case .editFirst: onTapPending(pending)
                    }
                }
            } label: {
                Image(systemName: checkedPendingID == pending.id
                      ? "checkmark.square.fill" : "square")
                    .cadenceFont(.title)
                    .foregroundStyle(checkedPendingID == pending.id
                                     ? CadenceTheme.positiveText : CadenceTheme.textSecondary)
                    .frame(width: SetCol.check, height: SetCol.check)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(action == .editFirst
                                ? "Enter set \(displayNumber)"
                                : (hasPartners
                                    ? "Log for \(pending.performerName), set \(displayNumber)"
                                    : "Log set \(displayNumber)"))
            .accessibilityHint(action == .editFirst
                               ? "Opens the set editor because a required number is missing."
                               : "Logs this set with the shown load and reps.")
            .accessibilityIdentifier("set.quickLog.\(context.name).\(pending.id)")
        }
        .padding(.vertical, 2)
        .opacity(isCurrentPending ? 1 : 0.72)
        .accessibilityRotorEntry(id: "pending-\(pending.id)", in: rotorNamespace)
        .overlay {
            if isGhost || isCurrentPending {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(CadenceTheme.accent.opacity(0.65),
                                  style: StrokeStyle(lineWidth: isGhost ? 1 : 1.5,
                                                     dash: isGhost ? [4, 3] : [5, 4]))
                    .padding(.horizontal, -4)
                    .accessibilityHidden(true)
            }
        }
    }

    func ghostPendingRow(_ pending: SessionRenderModel.PendingSetDisplay) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            quickLogPendingRow(pending, isGhost: true)
            Text("Suggested from your last set. Tap a number to change it.")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .padding(.leading, 4)
                .accessibilityIdentifier("set.ghost.note")
        }
    }

    private func targetWeightText(_ p: SessionRenderModel.PendingSetDisplay) -> String? {
        guard let kg = p.targetWeightKg else { return nil }
        if isNonWeighted { return "—" }
        if let exercise, SessionViewModel.isBodyweight(exercise), kg <= 0.001 {
            return String(localized: "bodyweight")
        }
        return Format.weight(kg, unit: unit)
    }

    private func targetWeightValueText(_ p: SessionRenderModel.PendingSetDisplay) -> String {
        if isNonWeighted { return "—" }
        if let exercise, SessionViewModel.isBodyweight(exercise),
           (p.targetWeightKg ?? 0) <= 0.001 {
            return "BW"
        }
        if let kg = p.targetWeightKg {
            return Format.weightValue(kg, unit: unit)
        }
        return "—"
    }

    /// Partner mode keeps the set number beside the WHO chip.
    private func setNumberText(_ number: Int, kind: SetKind) -> some View {
        let label = kind == .drop ? "D" : (kind == .warmup ? "W" : "\(number)")
        let color: Color = kind == .drop ? CadenceTheme.yogaSoft : (kind == .warmup ? CadenceTheme.attentionText : CadenceTheme.textSecondary)
        return Text(label)
            .cadenceFont(.captionMonospaced)
            .foregroundStyle(color)
            .frame(width: SetCol.setNumber)
    }

    private func ref(for p: SessionRenderModel.PendingSetDisplay) -> SessionRenderModel.PerformerRef? {
        p.performerID.flatMap { id in
            context.performerContexts.first { $0.performerID == id }
                .map { .init(personID: id, isMe: $0.isMe, name: $0.label) }
        }
    }
}
