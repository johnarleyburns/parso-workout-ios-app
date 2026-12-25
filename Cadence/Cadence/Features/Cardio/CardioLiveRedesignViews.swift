import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Top bar for live cardio screens (SPEC §3/§4.8): circular dismiss chevron
/// and circular "…" menu.
struct CardioLiveTopBar<MenuContent: View>: View {
    let onDismiss: () -> Void
    var canDismiss = true
    /// Locks the screen against accidental taps; nil hides the button.
    var onLock: (() -> Void)? = nil
    @ViewBuilder let menuContent: () -> MenuContent

    var body: some View {
        HStack {
            CadenceCircleButton(systemImage: "chevron.down", label: "Minimize",
                                isEnabled: canDismiss,
                                accessibilityIdentifier: "cardioLive.minimize") {
                onDismiss()
            }
            Spacer(minLength: 0)
            if let onLock {
                CadenceCircleButton(systemImage: "lock.open", label: "Lock screen",
                                    accessibilityIdentifier: "outdoor.lock", action: onLock)
            }
            Menu {
                menuContent()
            } label: {
                Image(systemName: "ellipsis")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .frame(width: CadenceTheme.circleButtonDiameter,
                           height: CadenceTheme.circleButtonDiameter)
                    .background(CadenceTheme.card, in: Circle())
                    .contentShape(Circle())
            }
            .cadenceStableMenu()
            .accessibilityLabel(Text("More"))
            .accessibilityIdentifier("cardioLive.more")
        }
    }
}

/// The mockup's live metric stack: large colored numerals with unit beside.
struct CardioLiveMetricStack: View {
    let metrics: [RedesignCardioMetric]
    let idPrefix: String

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            ForEach(metrics) { metric in
                RedesignLiveMetric(
                    title: LocalizedStringKey(metric.title),
                    value: metric.value,
                    unit: metric.unit,
                    tint: Self.tint(for: metric.kind),
                    identifier: "\(idPrefix).\(metric.kind.rawValue)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    static func tint(for kind: CardioLiveMetricKind) -> Color {
        switch kind {
        case .elapsed: return CadenceTheme.time
        case .distance: return CadenceTheme.distance
        case .pace, .split, .speed: return CadenceTheme.pace
        case .pulse: return CadenceTheme.heartRate
        }
    }
}

/// One primary action at a time: Pause while running; Resume plus the revealed
/// End workout (destructive) while paused.
struct CardioLiveActionBar: View {
    let isPaused: Bool
    let onPauseToggle: () -> Void
    let onEnd: () -> Void
    var onMinimize: (() -> Void)? = nil
    var onLap: (() -> Void)? = nil
    /// Offered when ending a workout that only just began.
    var onDiscard: (() -> Void)? = nil
    let idPrefix: String
    var pauseTint: Color = CadenceTheme.time
    @State private var confirmingEnd = false

    var body: some View {
        VStack(spacing: CadenceTheme.bottomBarGap) {
            if isPaused {
                Button(role: .destructive) {
                    confirmingEnd = true
                } label: {
                    Text("End workout")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadenceSecondaryButtonStyle(tint: CadenceTheme.destructive))
                .accessibilityIdentifier("\(idPrefix).end")
            }
            // One row while moving: less to hit by accident, more room to read.
            HStack(spacing: CadenceTheme.bottomBarGap) {
                if !isPaused, let onLap {
                    Button(action: onLap) {
                        Text("Lap").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(CadenceSecondaryButtonStyle(tint: CadenceTheme.distance))
                    .accessibilityIdentifier("\(idPrefix).lap")
                    .accessibilityHint("Finishes this lap and starts the next one")
                }
                CadencePrimaryButton(
                    title: isPaused ? "Resume" : "Pause",
                    tint: isPaused ? CadenceTheme.cardio : pauseTint) {
                        onPauseToggle()
                    }
                    .accessibilityIdentifier("\(idPrefix).pause")
                    .accessibilityHint(isPaused ? "Resumes the workout" : "Pauses the workout")
            }
            if isPaused, let onMinimize {
                ReturnToTodayButton(idPrefix: idPrefix, action: onMinimize)
            }
        }
        .confirmationDialog("End workout?", isPresented: $confirmingEnd,
                            titleVisibility: .visible) {
            Button("End workout", role: .destructive) { onEnd() }
                .accessibilityIdentifier("workout.endConfirm")
            if let onDiscard {
                Button("Discard Workout", role: .destructive) { onDiscard() }
                    .accessibilityIdentifier("workout.discard")
            }
            Button("Keep going", role: .cancel) {}
                .accessibilityIdentifier("workout.endCancel")
        }
    }
}

/// A small full-width pill used for phase/summary rows inside sheets.
struct CardioMetricRow: View {
    let title: LocalizedStringKey
    let value: String
    var tint: Color = CadenceTheme.textPrimary
    var identifier: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textSecondary)
            Spacer(minLength: 8)
            Text(verbatim: value)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(tint)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(ifPresent: identifier)
        }
        .frame(minHeight: CadenceTheme.rowMinHeight)
    }
}

/// Guided warm-up / cool-down overlay wrapper for steady cardio, reusing the
/// existing `GuidedPhaseOverlay` timer, +1 min, Pause and Skip/End behavior.
struct CardioGuidedPhaseOverlay: View {
    enum Phase {
        case warmup
        case cooldown
    }

    let phase: Phase
    let minutes: Int
    let type: CardioType
    var idPrefix: String
    var liveMetric: AnyView? = nil
    let onFinish: (_ elapsedSeconds: Int) -> Void

    private var title: String {
        switch phase {
        case .warmup:
            return String(localized: "Warm-up")
        case .cooldown:
            return String(localized: "Cool-down")
        }
    }

    private var subtitle: String {
        switch phase {
        case .warmup:
            return String(localized: "Easy pace")
        case .cooldown:
            return String(localized: "Walk it out")
        }
    }

    private var nextLabel: String {
        type.displayName
    }

    var body: some View {
        GuidedPhaseOverlay(
            title: title,
            minutes: minutes,
            tint: phase == .warmup ? CadenceTheme.success : CadenceTheme.cardio,
            idPrefix: idPrefix,
            soundsEnabled: true,
            emphasis: .timer,
            pauseShowsTitle: true,
            finishTitle: phase == .warmup ? String(localized: "Skip") : String(localized: "End"),
            finishSystemImage: "chevron.forward.2",
            finishTint: CadenceTheme.cardio,
            onFinish: onFinish,
            liveMetric: liveMetric ?? AnyView(GuidedPhaseLiveHRView(idPrefix: idPrefix)),
            subtitle: subtitle,
            nextLabel: nextLabel)
            .accessibilityIdentifier("\(idPrefix).cardioCover")
    }
}


/// Sheet with the redesign's circular dismiss button and Done-like close.
struct CardioInfoSheet<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: () -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    content()
                    Spacer(minLength: 0)
                    CadencePrimaryButton(title: "Done", tint: CadenceTheme.cardio) {
                        dismiss()
                    }
                    .accessibilityIdentifier("cardio.info.done")
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(CadenceTheme.background.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceCircleButton(systemImage: "chevron.down", label: "Close") {
                        dismiss()
                    }
                }
            }
        }
    }
}
