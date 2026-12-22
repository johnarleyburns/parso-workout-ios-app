import SwiftUI
import Combine
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Top bar for the redesigned strength surfaces (SPEC §4.6): segmented
/// exercise progress bar that opens Plan and the circular options button.
/// Minimizing lives in the options sheet (no always-visible collapse chevron).
struct StrengthFocusTopBar: View {
    let segments: [Double]
    let planAccessibilityLabel: String
    let onPlan: () -> Void
    let onOptions: () -> Void

    private var values: [Double] {
        segments.isEmpty ? [0] : segments
    }

    var body: some View {
        HStack(spacing: CadenceTheme.rowGap) {
            Color.clear
                .frame(width: CadenceTheme.circleButtonDiameter,
                       height: CadenceTheme.circleButtonDiameter)
                .accessibilityHidden(true)
            Button(action: onPlan) {
                HStack(spacing: 4) {
                    ForEach(Array(values.enumerated()), id: \.offset) { _, progress in
                        Capsule()
                            .fill(progress > 0 ? CadenceTheme.strength : CadenceTheme.elevated)
                            .frame(maxWidth: .infinity)
                            .frame(height: 4)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: CadenceTheme.hitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: planAccessibilityLabel))
            .accessibilityIdentifier("strength.progress")
            CadenceCircleButton(systemImage: "ellipsis",
                                label: "Workout options",
                                accessibilityIdentifier: "session.menu",
                                action: onOptions)
        }
    }
}

/// Stepper block used by both weight and reps on the set card.
private struct StrengthStepperBlock: View {
    let valueText: String
    let caption: String
    let valueAccessibilityLabel: String
    let valueAccessibilityValue: String
    let decreaseLabel: LocalizedStringKey
    let increaseLabel: LocalizedStringKey
    let identifierPrefix: String
    let metricPointSize: Double
    let onDecrease: () -> Void
    let onIncrease: () -> Void
    let onTapValue: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: CadenceTheme.rowGap) {
                stepButton("minus", label: decreaseLabel,
                           identifier: "\(identifierPrefix).minus", action: onDecrease)
                Button(action: onTapValue) {
                    CadenceMetricText(text: valueText, weight: .heavy,
                                      pointSize: metricPointSize)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .frame(minWidth: CadenceTheme.hitTarget, minHeight: 64)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: valueAccessibilityLabel))
                .accessibilityValue(Text(verbatim: valueAccessibilityValue))
                .accessibilityHint("Opens the keypad")
                .accessibilityIdentifier("\(identifierPrefix).value")
                stepButton("plus", label: increaseLabel,
                           identifier: "\(identifierPrefix).plus", action: onIncrease)
            }
            Text(caption)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textSecondary)
        }
    }

    private func stepButton(_ symbol: String,
                            label: LocalizedStringKey,
                            identifier: String,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .cadenceFont(.title)
                .foregroundStyle(CadenceTheme.textPrimary)
                .frame(minWidth: 56, minHeight: 56)
                .background(CadenceTheme.card, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

/// The primary Set card (SPEC §4.6 `Set` / `Fresh`).
struct StrengthSetCardSurface: View {
    let exercise: Exercise?
    let draft: StrengthFocusDraft
    let plateCaption: String?
    let showsLastTime: Bool
    let showsPlates: Bool
    let isEditing: Bool
    let isLarge: Bool
    var isCompactHeight: Bool = false
    let onTapHowTo: () -> Void
    let onDecreaseWeight: () -> Void
    let onIncreaseWeight: () -> Void
    let onTapWeight: () -> Void
    let onDecreaseReps: () -> Void
    let onIncreaseReps: () -> Void
    let onTapReps: () -> Void
    let onTapLastTime: () -> Void
    let onTapPlates: () -> Void

    private var displayWeight: String {
        if draft.nonWeighted { return "—" }
        return draft.weightDisplayText.isEmpty ? "—" : draft.weightDisplayText
    }

    private var mainMuscle: String? {
        guard let exercise else { return nil }
        let direct = exercise.directMuscles.isEmpty
            ? MuscleGroup.canonicalize(exercise.primaryMuscles) : exercise.directMuscles
        return MuscleGroup.sorted(direct).first?.displayName
    }

    private var setProgressText: String {
        String(localized: "Set \(draft.setNumber) of \(max(draft.setTotal, draft.setNumber))")
    }

    private var name: String {
        exercise?.name.localizedExerciseName ?? ""
    }

    private var metricSize: Double {
        StrengthSetCardLayoutPolicy.metricSize(isCompactHeight: isCompactHeight)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: isLarge ? 28 : (isCompactHeight ? 14 : 20)) {
            Button(action: onTapHowTo) {
                ExercisePhotoRow(
                    imageName: exercise?.imageName
                        ?? ExerciseLibrary.template(matching: exercise?.name ?? "")?.imageName,
                    exerciseID: exercise?.id ?? draft.exerciseID,
                    customPhotoCount: exercise?.customPhotoData.count ?? 0,
                    slotPrefix: "strength.set.photo",
                    fixedHeight: CGFloat(StrengthSetCardLayoutPolicy.resolvedBandHeight(
                        isCompactHeight: isCompactHeight)),
                    allowsPhotoZoom: false)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("How to do \(name)"))
            .accessibilityIdentifier("strength.set.photo")
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: name)
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Text(verbatim: setProgressText)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                    if let mainMuscle {
                        Button(action: onTapHowTo) {
                            Text(verbatim: mainMuscle)
                                .cadenceFont(.captionSemibold)
                                .foregroundStyle(CadenceTheme.strength)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(CadenceTheme.strength.opacity(0.16), in: Capsule())
                                .frame(minHeight: CadenceTheme.hitTarget)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Muscle focus: \(mainMuscle)"))
                        .accessibilityHint("Shows how-to and muscles")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .contain)

            VStack(spacing: isCompactHeight ? 12 : 20) {
                StrengthStepperBlock(
                    valueText: displayWeight,
                    caption: draft.unit.abbreviation,
                    valueAccessibilityLabel: draft.bodyweight ? "Added weight" : "Weight",
                    valueAccessibilityValue: "\(displayWeight) \(draft.unit.abbreviation)",
                    decreaseLabel: "Decrease weight",
                    increaseLabel: "Increase weight",
                    identifierPrefix: "strength.set.weight",
                    metricPointSize: metricSize,
                    onDecrease: onDecreaseWeight,
                    onIncrease: onIncreaseWeight,
                    onTapValue: onTapWeight)
                StrengthStepperBlock(
                    valueText: "\(draft.reps)",
                    caption: String(localized: "reps"),
                    valueAccessibilityLabel: "Reps",
                    valueAccessibilityValue: "\(draft.reps)",
                    decreaseLabel: "Decrease reps",
                    increaseLabel: "Increase reps",
                    identifierPrefix: "strength.set.reps",
                    metricPointSize: metricSize,
                    onDecrease: onDecreaseReps,
                    onIncrease: onIncreaseReps,
                    onTapValue: onTapReps)
            }
            .frame(maxWidth: .infinity)

            if let plateCaption {
                Text(verbatim: plateCaption)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }

            if showsLastTime || showsPlates {
                HStack(spacing: CadenceTheme.chipGap) {
                    if showsLastTime {
                        chip(title: "Last time", identifier: "strength.set.lastTime",
                             action: onTapLastTime)
                    }
                    if showsPlates {
                        chip(title: "Plates", identifier: "strength.set.plates",
                             action: onTapPlates)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(.horizontal, CadenceTheme.pagePaddingCompact)
        .padding(.top, isLarge ? 28 : 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityIdentifier(isEditing ? "strength.set.editing" : "strength.set.card")
    }

    private func chip(title: LocalizedStringKey, identifier: String,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .cadenceFont(.bodyMedium)
                .foregroundStyle(CadenceTheme.textPrimary)
                .padding(.horizontal, 16)
                .frame(minHeight: CadenceTheme.hitTarget)
                .background(CadenceTheme.card, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

/// Rest surface: countdown ring, +30 s, the just-logged set's exercise, and the
/// optional effort chips (SPEC §4.6 `Rest`). The timer tick publishes only real
/// end-time changes.
struct StrengthRestSurface: View {
    @Bindable var rest: RestTimerModel
    let restState: LoggedSetRestState
    let exercise: Exercise?
    let nextSetText: String
    let effortMode: WatchEffortMode
    let selectedRPE: Double?
    let onAdd30: () -> Void
    let onSelectEffort: (RestEffortChoice) -> Void
    let onComplete: () -> Void
    let onChange: (Date?) -> Void

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var ringProgress: Double {
        guard rest.total > 0 else { return 0 }
        return min(1, max(0, 1 - Double(rest.remaining) / Double(rest.total)))
    }

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .stroke(CadenceTheme.card, lineWidth: 8)
                Circle()
                    .trim(from: 0, to: max(0.001, ringProgress))
                    .stroke(CadenceTheme.strength,
                            style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                CadenceMetricText(text: Format.clock(rest.remaining), weight: .heavy)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .accessibilityLabel("Rest timer, \(rest.remaining) seconds remaining")
                    .accessibilityIdentifier("rest.remaining")
            }
            .frame(width: 220, height: 220)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("rest.ring")

            Button(action: onAdd30) {
                Text("+30 s")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .padding(.horizontal, 18)
                    .frame(minHeight: CadenceTheme.hitTarget)
                    .background(CadenceTheme.card, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("rest.add30")
            .accessibilityLabel("Add 30 seconds")

            HStack(spacing: 12) {
                ExerciseThumbnail(
                    imageName: exercise?.imageName
                        ?? ExerciseLibrary.template(matching: exercise?.name ?? "")?.imageName,
                    exerciseID: exercise?.id ?? restState.exerciseID,
                    customPhotoCount: exercise?.customPhotoData.count ?? 0,
                    compact: true,
                    customSize: CGFloat(StrengthSetCardLayoutPolicy.restImageSize),
                    slotID: "strength.rest.card",
                    accessibilityIdentifierSuffix: restState.exerciseID.uuidString)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: restState.exerciseName.localizedExerciseName)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: nextSetText)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .accessibilityElement(children: .contain)

            VStack(alignment: .leading, spacing: 12) {
                Text(effortMode == .rir ? LocalizedStringKey("Reps left?") : LocalizedStringKey("RPE"))
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                HStack(spacing: CadenceTheme.chipGap) {
                    ForEach(RestEffortChoice.choices(for: effortMode)) { choice in
                        let isSelected = selectedRPE.flatMap { RestEffortChoice.choice(forRPE: $0) } == choice
                        Button {
                            onSelectEffort(choice)
                        } label: {
                            Text(verbatim: choice.label(mode: effortMode))
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(isSelected ? CadenceTheme.onAccent : CadenceTheme.textPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: CadenceTheme.hitTarget)
                                .background(isSelected ? CadenceTheme.strength : CadenceTheme.elevated,
                                            in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("strength.rest.effort.\(choice.rawValue)")
                        .accessibilityLabel(Text(verbatim: choice.label(mode: effortMode)))
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
            .padding(CadenceTheme.cardInset)
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("strength.rest.effort")
        }
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .top)
        .onReceive(timer) { _ in
            let wasRunning = rest.isRunning
            let previousEnd = rest.endsAt
            rest.tick()
            if rest.endsAt != previousEnd { onChange(rest.endsAt) }
            if wasRunning && !rest.isRunning { onComplete() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("strength.rest.surface")
    }
}
