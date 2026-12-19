import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct CompactExerciseRow: View {
    let exercise: EditableExercise
    let unit: MeasurementUnitPreference
    let exerciseInfo: Exercise?
    let onSwap: (() -> Void)?
    let onExclude: (() -> Void)?
    let onInfo: (() -> Void)?
    let onRemove: (() -> Void)?
    let lastTimeText: String?
    @State private var expanded = false
    @State private var compactThumbnail = false

    init(exercise: EditableExercise, unit: MeasurementUnitPreference,
         exerciseInfo: Exercise? = nil, onSwap: (() -> Void)? = nil,
         onExclude: (() -> Void)? = nil,
         onInfo: (() -> Void)? = nil,
         onRemove: (() -> Void)? = nil,
         lastTimeText: String? = nil) {
        self.exercise = exercise
        self.unit = unit
        self.exerciseInfo = exerciseInfo
        self.onSwap = onSwap
        self.onExclude = onExclude
        self.onInfo = onInfo
        self.onRemove = onRemove
        self.lastTimeText = lastTimeText
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(LayoutMetrics.cardHeadingSpacing)) {
            HStack(alignment: .center, spacing: 8) {
                ExerciseThumbnail(
                    imageName: exerciseInfo?.imageName,
                    exerciseID: exerciseInfo?.id,
                    customPhotoCount: exerciseInfo?.customPhotoData.count ?? 0,
                    compact: compactThumbnail,
                    slotID: "plan",
                    onOpenDetails: onInfo,
                    accessibilityIdentifierSuffix: exercise.id.uuidString)
                    .padding(.trailing, 2)
                Button(action: toggleExpanded) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(exercise.name.localizedExerciseName).cadenceFont(.bodySemibold)
                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if onSwap != nil || onInfo != nil || onRemove != nil
                    || (onExclude != nil && exerciseInfo != nil) {
                    Menu {
                        if let onInfo {
                            Button(action: onInfo) {
                                Label("Exercise details", systemImage: "info.circle")
                            }
                            .accessibilityIdentifier("editor.exerciseInfo.\(exercise.name)")
                        }
                        if let onSwap {
                            Button(action: onSwap) {
                                Label("Swap Exercise", systemImage: "arrow.triangle.2.circlepath")
                            }
                            .accessibilityIdentifier("editor.swapExercise.\(exercise.name)")
                        }
                        if onExclude != nil, exerciseInfo != nil {
                            Button {
                                onExclude?()
                            } label: {
                                Label("Don't Suggest This Exercise", systemImage: "hand.raised")
                            }
                            .accessibilityIdentifier("editor.excludeExercise.\(exercise.name)")
                        }
                        if let onRemove {
                            Button(role: .destructive, action: onRemove) {
                                Label("Remove", systemImage: "trash")
                            }
                            .accessibilityIdentifier("editor.removeExercise.\(exercise.name)")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .frame(width: 36, height: 36)
                    }
                    .cadenceStableMenu()
                    .accessibilityIdentifier("editor.exerciseMenu.\(exercise.name)")
                    .accessibilityLabel("Exercise options")
                }

                Button(action: toggleExpanded) {
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .frame(minWidth: 28, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if expanded {
                VStack(alignment: .leading, spacing: CGFloat(LayoutMetrics.cardRowSpacing)) {
                    if performerPlans.isEmpty {
                        Text("Plan: \(ownerLine)")
                            .cadenceFont(.bodyMonospaced)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .lineLimit(2)
                    } else {
                        ForEach(performerPlans) { plan in
                            performerRow(plan)
                        }
                    }
                    if let lastTimeText {
                        Text("Last time: \(lastTimeText)")
                            .cadenceFont(.bodyMonospaced)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .lineLimit(3)
                            .accessibilityIdentifier("editor.exerciseLastTime.\(exercise.name)")
                    }
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            let compact = width > 0 && width < 300
            if compact != compactThumbnail { compactThumbnail = compact }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("editor.compactExercise.\(exercise.name)")
        .accessibilityValue(accessibilityValue)
    }

    private func toggleExpanded() {
        withAnimation(.snappy(duration: 0.2)) { expanded.toggle() }
        Haptics.selection()
    }

    /// One line per performer, `Me` first (field test 2026-08-18 #4). A solo plan
    /// keeps the single unlabelled line it has always had.
    private func performerRow(_ plan: EditablePerformerPlan) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(plan.name)
                .cadenceFont(plan.isMe ? .bodySemibold : .body)
                .frame(width: 64, alignment: .leading)
            Text("Plan: \(PlanFormatting.setsLine(plan.sets, isBodyweight: isBodyweight, unit: unit))")
                .cadenceFont(.bodyMonospaced)
                .foregroundStyle(CadenceTheme.textSecondary)
                .lineLimit(2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("editor.exercisePerformer.\(exercise.name).\(plan.name)")
    }

    private var performerPlans: [EditablePerformerPlan] {
        PlanFormatting.orderedPerformerPlans(exercise)
    }

    /// `BW` is a statement about the movement, not about missing data: a loaded
    /// lift with no resolvable history renders an em dash rather than claiming it
    /// is a bodyweight exercise (field test 2026-08-18 #2, decision D4).
    private var isBodyweight: Bool { ExerciseLoading.isBodyweight(named: exercise.name) }

    private var ownerLine: String {
        PlanFormatting.setsLine(exercise.sets, isBodyweight: isBodyweight, unit: unit)
    }

    private var accessibilityValue: String {
        guard !performerPlans.isEmpty else {
            return PlanFormatting.setsLine(exercise.sets, isBodyweight: isBodyweight,
                                           unit: unit, separator: ", ")
        }
        return performerPlans.map {
            "\($0.name): \(PlanFormatting.setsLine($0.sets, isBodyweight: isBodyweight, unit: unit, separator: ", "))"
        }
        .joined(separator: ". ")
    }
}
