import SwiftUI
import Combine
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Rest surface: countdown ring, +30 s, the NEXT exercise/set, and optional
/// effort entry hidden behind a compact "RPE / RIR" disclosure. The timer
/// tick publishes only real end-time changes.
struct StrengthRestSurface: View {
    @Bindable var rest: RestTimerModel
    let restState: LoggedSetRestState
    let nextExercise: Exercise?
    let nextSetText: String?
    let showsEffort: Bool
    let effortMode: WatchEffortMode
    let selectedRPE: Double?
    let onAdd30: () -> Void
    let onSelectEffort: (RestEffortChoice) -> Void
    let onSelectEffortMode: (WatchEffortMode) -> Void
    let onOpenNextExercise: () -> Void
    let onAddExercise: () -> Void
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

            if showsEffort { effortCard }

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

            nextUpCard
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

    private var nextUpCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Next up:")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityIdentifier("rest.nextUp.label")
            if let nextExercise {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: nextExercise.name.localizedExerciseName)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let nextSetText, !nextSetText.isEmpty {
                            Text(verbatim: nextSetText)
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("rest.nextUp.detail")
                        }
                    }
                    Spacer(minLength: 0)
                    Button(action: onOpenNextExercise) {
                        Image(systemName: "chevron.right")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .frame(width: CadenceTheme.hitTarget, height: CadenceTheme.hitTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Exercise details for \(nextExercise.name.localizedExerciseName)")
                    .accessibilityIdentifier("rest.nextUp.open")
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("No more exercises planned")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("rest.nextUp.none")
                    CadenceActionButton(title: String(localized: "Add Exercise"),
                                        systemImage: "plus",
                                        tint: CadenceTheme.strength) {
                        onAddExercise()
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("rest.nextUp.addExercise")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CadenceTheme.pagePaddingCompact)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("rest.nextUp")
    }

    private var effortCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: CadenceTheme.chipGap) {
                Text("RPE / RIR")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                Spacer(minLength: 6)
                ForEach(WatchEffortMode.allCases) { mode in
                    let selected = effortMode == mode
                    Button {
                        onSelectEffortMode(mode)
                        Haptics.selection()
                    } label: {
                        Text(verbatim: mode.displayName)
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(selected ? CadenceTheme.onAccent : CadenceTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 30)
                            .background(selected ? CadenceTheme.strength : CadenceTheme.elevated,
                                        in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("strength.rest.effortMode.\(mode.rawValue)")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Text(effortMode == .rir ? LocalizedStringKey("Reps left?") : LocalizedStringKey("RPE"))
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
            HStack(spacing: CadenceTheme.chipGap) {
                ForEach(RestEffortChoice.choices(for: effortMode)) { choice in
                    let isSelected = selectedRPE.flatMap {
                        RestEffortChoice.choice(forRPE: $0)
                    } == choice
                    Button {
                        onSelectEffort(choice)
                    } label: {
                        Text(verbatim: choice.label(mode: effortMode))
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(isSelected ? CadenceTheme.onAccent : CadenceTheme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 38)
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
        .padding(.horizontal, CadenceTheme.cardInset)
        .padding(.vertical, 10)
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
        .padding(.horizontal, CadenceTheme.pagePaddingCompact)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("strength.rest.effort")
    }
}
