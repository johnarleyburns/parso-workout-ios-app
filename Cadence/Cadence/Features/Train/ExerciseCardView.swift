import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct ExerciseCardView: View {
    let context: SessionRenderModel.ExerciseContext
    let prSetIDs: Set<UUID>
    let roster: [RosterEntry]
    let hasPartners: Bool
    let unit: MeasurementUnitPreference
    let prRule: PRRule
    let prescriptionText: String?
    let plannedSetsText: String?
    let isExpanded: Bool
    let isCurrent: Bool
    let compactSummary: String
    let rotorNamespace: Namespace.ID
    let onToggleExpansion: () -> Void

    let isInlineActive: Bool
    let inlineEditingSetID: UUID?
    let isNonWeighted: Bool
    let wouldBePR: ((Double, Int) -> Bool)?

    let onTapSet: (SessionRenderModel.SetDisplay) -> Void
    let onTapPending: (SessionRenderModel.PendingSetDisplay) -> Void
    let onQuickLog: (SessionRenderModel.PendingSetDisplay) -> Void
    let quickLogAction: (SessionRenderModel.PendingSetDisplay) -> QuickLogPolicy.Action
    let onSetKind: (SessionRenderModel.SetDisplay, SetKind) -> Void
    /// A dashed suggested row for an enter-as-you-go exercise (R4).
    let ghost: SessionRenderModel.PendingSetDisplay?
    let onRepeat: () -> Void
    let onAddSet: () -> Void
    let onChangeExercise: () -> Void
    let onRemoveExercise: () -> Void
    let onInfo: () -> Void
    let exercise: Exercise?
    let onDeleteSet: (SessionRenderModel.SetDisplay) -> Void
    let onCancelInline: () -> Void
    let onActivity: () -> Void

    @State private var setToDelete: SessionRenderModel.SetDisplay?
    @State private var ghostPulse = false
    @State private var showingOptions = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(LayoutMetrics.cardHeadingSpacing)) {
            headerRow
            if isExpanded { contextLines }
            if isExpanded && (!context.sets.isEmpty || (isInlineActive && inlineEditingSetID == nil) || context.pendingCount > 0 || ghost != nil) {
                setColumnHeader
            }

            if isExpanded {
                ForEach(context.sets) { set in
                    completedSetRow(set)
                    Divider()
                }
                ForEach(context.pendingSets.isEmpty ? context.pendingReps.enumerated().map { offset, reps in SessionRenderModel.PendingSetDisplay(performerID: nil, performerName: "Me", setIndex: context.sets.filter { !$0.isWarmup }.count + offset, targetReps: reps, targetWeightKg: nil) } : context.pendingSets) { pending in
                    quickLogPendingRow(pending)
                    Divider()
                }
                if let ghost, context.pendingSets.isEmpty {
                    ghostPendingRow(ghost)
                        .opacity(ghostPulse ? 0.58 : 1)
                        .onAppear {
                            guard !reduceMotion else { return }
                            ghostPulse = false
                            withAnimation(.easeInOut(duration: 1.15).repeatForever(autoreverses: true)) {
                                ghostPulse = true
                            }
                        }
                }

                actionButtons
            }
        }
        .padding(CGFloat(LayoutMetrics.cardPadding - 4))
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard(isCurrent ? .hero : .standard)
        .swipeToDelete(enabled: !isExpanded,
                       accessibilityLabel: String(localized: "Remove exercise")) {
            onRemoveExercise()
        }
        .confirmationDialog("Delete this set?", isPresented: Binding(
            get: { setToDelete != nil },
            set: { if !$0 { setToDelete = nil } }
        ), titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let set = setToDelete { onDeleteSet(set) }
                setToDelete = nil
            }
            Button("Cancel", role: .cancel) { setToDelete = nil }
        } message: {
            Text("The set will be removed from this workout.")
        }
    }

    private var headerRow: some View {
        HStack {
            Button(action: onToggleExpansion) {
                HStack(spacing: 8) {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.bold)).foregroundStyle(.secondary).frame(width: SetCol.disclosure)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(context.name.localizedExerciseName).font(.headline).lineLimit(1)
                            if isCurrent { Image(systemName: "arrow.right.circle.fill").foregroundStyle(.green).font(.caption) }
                        }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(isExpanded ? "exercise.expanded" : "exercise.collapsed")
            .accessibilityValue(context.exerciseID.uuidString)
            .accessibilityLabel("\(context.name), \(compactSummary), \(isExpanded ? "expanded" : "collapsed")")
            .accessibilityAddTraits(.isButton)
            Spacer()
            if isExpanded {
                // A toolbar-style `Menu` was re-presented on every timer tick
                // (the field report's once-a-second flash). A stable button +
                // dialog keeps the menu state independent of the live workout.
                Button {
                    showingOptions = true
                } label: {
                    Image(systemName: "ellipsis").font(.headline)
                        .foregroundStyle(.secondary)
                        .frame(width: SetCol.tap, height: SetCol.tap)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("exercise.menu.\(context.name)")
                .accessibilityLabel("Exercise options")
                .confirmationDialog("Exercise options", isPresented: $showingOptions,
                                    titleVisibility: .visible) {
                    if exercise != nil {
                        Button { onInfo() } label: {
                            Label("Exercise details", systemImage: "info.circle")
                        }
                        .accessibilityIdentifier("exercise.info.\(context.name)")
                    }
                    Button { onChangeExercise() } label: {
                        Label("Change exercise", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .accessibilityIdentifier("exercise.changeExercise.\(context.name)")
                    Button(role: .destructive) { onRemoveExercise() } label: {
                        Label("Remove exercise", systemImage: "trash")
                    }
                    .accessibilityIdentifier("exercise.removeExercise.\(context.name)")
                    Button("Cancel", role: .cancel) {}
                }
            }
        }
    }

    @ViewBuilder
    private var contextLines: some View {
        if !context.performerContexts.isEmpty || plannedSetsText != nil {
            VStack(alignment: .leading, spacing: 4) {
                if let plannedSetsText, !plannedSetsText.isEmpty {
                    Text("Plan: \(plannedSetsText)")
                        .font(.caption).foregroundStyle(.secondary)
                        .accessibilityIdentifier("exercise.plan")
                }
                ForEach(context.performerContexts, id: \.label) { pc in
                    performerContextView(pc)
                }
            }
        }
    }

    @ViewBuilder
    private func performerContextView(_ pc: SessionRenderModel.PerformerContext) -> some View {
        if context.hasPartners {
            VStack(alignment: .leading, spacing: 1) {
                Text(pc.label).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                if !pc.lastTimeSets.isEmpty {
                    Text(String(localized: "Last time: ") + pc.lastTimeSets.map { SessionRenderModel.setLineText($0, unit: unit) }.joined(separator: ", "))
                        .font(.caption).foregroundStyle(.secondary)
                        .accessibilityIdentifier("exercise.lastTime.\(pc.label)")
                }
                if let pr = pc.pr {
                    Text("PR: \(Format.weight(pr, unit: unit)) · \(pc.prRuleName)")
                        .font(.caption).foregroundStyle(.secondary)
                        .accessibilityIdentifier("exercise.pr.\(pc.label)")
                }
            }
        } else {
            if !pc.lastTimeSets.isEmpty {
                Text(String(localized: "Last time: ") + pc.lastTimeSets.map { SessionRenderModel.setLineText($0, unit: unit) }.joined(separator: ", "))
                    .font(.caption).foregroundStyle(.secondary)
                    .accessibilityIdentifier("exercise.lastTime")
            }
            if let pr = pc.pr {
                Text("PR: \(Format.weight(pr, unit: unit)) · \(pc.prRuleName)")
                    .font(.caption).foregroundStyle(.secondary)
                    .accessibilityIdentifier("exercise.pr")
            }
        }
    }

    private var setColumnHeader: some View {
        HStack(spacing: SetCol.gap) {
            Text("Set")
                .frame(width: hasPartners ? SetCol.who : SetCol.num, alignment: .center)
            Text(isNonWeighted ? "Non-weighted" : unit.abbreviation)
                .frame(maxWidth: .infinity, alignment: .center)
                .accessibilityLabel("Weight in \(unit.abbreviation)")
            Text("Reps")
                .frame(width: SetCol.reps, alignment: .center)
            Text("RPE")
                .frame(width: SetCol.rpe, alignment: .center)
            Button { onAddSet() } label: {
                Image(systemName: "plus").font(.caption.weight(.bold))
                    .frame(width: SetCol.check, height: 24).contentShape(Rectangle())
            }
            .buttonStyle(.plain).foregroundStyle(.tint)
            .accessibilityIdentifier("set.add.\(context.name)")
        }
        .font(.caption2).textCase(.uppercase).foregroundStyle(.tertiary)
        .lineLimit(1)
        .padding(.horizontal, 2)
    }

    @ViewBuilder
    private func completedSetRow(_ set: SessionRenderModel.SetDisplay) -> some View {
        let number = setNumber(set)
        let kindLabel = set.kind == .drop ? "D" : (set.isWarmup ? "W" : number)
        let kindColor: Color = set.kind == .drop ? .purple : (set.isWarmup ? .orange : .secondary)
        let descriptor = SetRowAccessibility.completed(exercise: context.name, setNumber: number, weight: set.usesBodyweight && set.weight <= 0 ? "bodyweight" : "\(Format.weightValue(set.weight, unit: unit)) \(unit.abbreviation)", reps: set.reps, rpe: set.rpe.map { Int($0.rounded()) }, performer: set.performedBy?.name, isWarmup: set.isWarmup)
        HStack(spacing: SetCol.gap) {
            if hasPartners {
                HStack(spacing: 2) {
                    Text(kindLabel)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(kindColor)
                        .frame(width: SetCol.setNumber)
                    performerChipView(set.performedBy)
                }
                .frame(width: SetCol.who, alignment: .center)
            } else {
                setKindMenu(set)
            }

            Button { onTapSet(set) } label: {
                if set.usesBodyweight && set.weight <= 0 {
                    Text("BW").monospacedDigit().lineLimit(1)
                        .frame(maxWidth: .infinity)
                } else {
                    Text(isNonWeighted ? "—" : Format.weightValueQuarter(set.weight, unit: unit))
                        .monospacedDigit().lineLimit(1)
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("set.editWeight.\(context.name).\(number)")

            Button { onTapSet(set) } label: {
                Text("\(set.reps)").monospacedDigit().frame(width: SetCol.reps)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("set.editReps.\(context.name).\(number)")

            Button { onTapSet(set) } label: {
                rpeBadge(set)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("set.editRPE.\(context.name).\(number)")

            if prSetIDs.contains(set.setID) {
                Image(systemName: "trophy.fill").foregroundStyle(.orange)
                    .frame(width: SetCol.check)
                    .accessibilityIdentifier("set.prBadge")
                    .accessibilityLabel("Personal record")
            } else {
                Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(.green)
                    .frame(width: SetCol.check)
                    .accessibilityLabel("Set completed")
            }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .swipeToDelete(accessibilityLabel: set.isWarmup
                       ? String(localized: "Delete warm-up set")
                       : String(localized: "Delete set \(number)")) {
            setToDelete = set
        }
        .contextMenu { setRowMenu(set) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("set.row.\(context.name).\(number)").accessibilityLabel(descriptor.label).accessibilityHint(descriptor.hint).accessibilityRotorEntry(id: set.setID, in: rotorNamespace)
        .accessibilityAction(named: "Edit set") { onTapSet(set) }
        .accessibilityAction(named: "Repeat set") { onRepeat() }
        .accessibilityAction(named: "Delete set") { setToDelete = set }
    }

    @ViewBuilder
    private func rpeBadge(_ set: SessionRenderModel.SetDisplay) -> some View {
        if let rpe = set.rpe, !set.isWarmup {
            Text("\(Int(rpe.rounded()))")
                .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                .padding(.horizontal, 3).padding(.vertical, 1)
                .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 3))
                .frame(width: SetCol.rpe)
                .accessibilityIdentifier("set.rpe.\(context.name).\(setNumber(set))")
                .accessibilityLabel("RPE \(Int(rpe.rounded()))")
        } else {
            Color.clear.frame(width: SetCol.rpe)
        }
    }

    private func setNumber(_ set: SessionRenderModel.SetDisplay) -> String {
        if set.isWarmup { return "" }
        let performerID: UUID? = set.isOwnerSet ? nil : set.performedBy?.personID
        let workingBefore = context.sets.prefix { $0.setID != set.setID }.filter {
            !$0.isWarmup && (performerID == nil
                ? $0.isOwnerSet
                : $0.performedBy?.personID == performerID)
        }
        return String(workingBefore.count + 1)
    }

    /// Tap the set number to change its semantic: Normal / Warm-up / Drop.
    private func setKindMenu(_ set: SessionRenderModel.SetDisplay) -> some View {
        Menu {
            Button {
                onSetKind(set, .working)
            } label: {
                Label("Normal set", systemImage: set.kind == .working ? "checkmark" : "circle")
            }
            Button {
                onSetKind(set, .warmup)
            } label: {
                Label("Warm-up", systemImage: set.kind == .warmup ? "checkmark" : "flame")
            }
            Button {
                onSetKind(set, .drop)
            } label: {
                Label("Drop set", systemImage: set.kind == .drop ? "checkmark" : "arrow.down.right")
            }
        } label: {
            setIndexBadge(setNumber(set), isWarmup: set.kind == .warmup,
                          isDrop: set.kind == .drop)
                .frame(width: SetCol.num, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Set type, \(set.kind.displayName)")
        .accessibilityHint("Choose normal, warm-up, or drop set.")
        .accessibilityIdentifier("set.kind.\(context.name).\(setNumber(set))")
    }

    private var actionButtons: some View {
        HStack(spacing: CGFloat(LayoutMetrics.cardRowSpacing)) {
            Button { onAddSet() } label: {
                Label("Add set", systemImage: "plus").frame(maxWidth: .infinity).lineLimit(1)
            }
            .buttonStyle(.bordered).accessibilityIdentifier("set.add.\(context.name)")
        }
        .controlSize(.regular)
        .padding(.top, CGFloat(LayoutMetrics.cardRowSpacing))
    }
    @ViewBuilder
    private func setRowMenu(_ set: SessionRenderModel.SetDisplay) -> some View {
        Button { onTapSet(set) } label: {
            Label("Edit set", systemImage: "pencil")
        }
        Button {
            onSetKind(set, set.kind == .warmup ? .working : .warmup)
        } label: {
            Label(set.kind == .warmup ? "Mark as working set" : "Mark as warm-up",
                  systemImage: set.kind == .warmup ? "flame" : "flame.fill")
        }
        Button {
            onSetKind(set, .drop)
        } label: {
            Label("Mark as drop set", systemImage: "arrow.down.right")
        }
    }
    @ViewBuilder
    func performerChipView(_ ref: SessionRenderModel.PerformerRef?) -> some View {
        let label = ref?.isMe ?? true ? "M" : String((ref?.name ?? "?").prefix(1)).uppercased()
        let ids = roster.compactMap { $0.isMe ? nil : $0.personID }
        let color = PartnerPalette.color(for: ref?.personID, among: ids)
        Text(label)
            .font(.caption2.weight(.semibold)).foregroundStyle(.white)
            .frame(width: SetCol.chip, height: SetCol.chip)
            .background(color, in: Circle())
            .accessibilityIdentifier("set.performer.\(ref?.isMe ?? true ? "Me" : (ref?.name ?? "?"))")
    }
}
