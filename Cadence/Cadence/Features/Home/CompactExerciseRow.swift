import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct CompactExerciseRow: View {
    let exercise: EditableExercise
    let unit: MeasurementUnitPreference
    let onInfo: (() -> Void)?
    let onRemove: (() -> Void)?
    let lastTimeText: String?
    @State private var expanded = false

    init(exercise: EditableExercise, unit: MeasurementUnitPreference,
         onInfo: (() -> Void)? = nil,
         onRemove: (() -> Void)? = nil,
         lastTimeText: String? = nil) {
        self.exercise = exercise
        self.unit = unit
        self.onInfo = onInfo
        self.onRemove = onRemove
        self.lastTimeText = lastTimeText
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(LayoutMetrics.cardHeadingSpacing)) {
            HStack(alignment: .center, spacing: 8) {
                Button(action: toggleExpanded) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(exercise.name.localizedExerciseName)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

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
                    HStack(spacing: 10) {
                        if let onInfo {
                            Button(action: onInfo) {
                                Text("Details")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(CadenceSecondaryButtonStyle())
                            .accessibilityIdentifier("editor.exerciseDetails.\(exercise.name)")
                        }
                        if let onRemove {
                            Button(role: .destructive, action: onRemove) {
                                Text("Remove")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(CadenceSecondaryButtonStyle(tint: CadenceTheme.destructive))
                            .accessibilityIdentifier("editor.removeExercise.\(exercise.name)")
                        }
                    }
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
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
