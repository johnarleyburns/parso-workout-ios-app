import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

enum HRSourceChoice { case bluetooth, watch, none }

extension HRSourceChoice {
    init(_ source: PreWorkoutHRContinue) {
        switch source {
        case .watch: self = .watch
        case .bluetooth: self = .bluetooth
        case .none: self = .none
        }
    }
}

/// Pre-workout heart-rate connection screen.
/// Shown before cardio/interval/strength workouts so the user can connect a
/// Bluetooth chest strap, see live HR, then press Start when ready.
/// Connecting does NOT start the workout — "Start Workout" is a
/// separate deliberate button so the user can verify their HR data first.
///
/// `onContinue(useHR)` proceeds to the workout — `true` if the user is
/// capturing HR from a strap, `false` to record without HR.
///
/// The root is deliberately observation-free: live strap/watch reads and the
/// 1 Hz relay freshness tick live in `PreWorkoutHRLeaves.swift`, so a heart-rate
/// sample or timer tick only redraws its small leaf, never this whole gate.
struct PreWorkoutHRView: View {
    let workoutType: CardioType?
    var showsIntensityEstimate = false
    /// When present, lets the same gate also choose Steady State vs Intervals
    /// for cardio types whose setup screen has no separate mode step.
    var cardioMode: Binding<CardioTrainingMode>? = nil
    var intervalSelection: Binding<CardioIntervalSelection>? = nil
    let onContinue: (_ source: HRSourceChoice, _ estimate: EstimatedCardioIntensity?) -> Void
    let onCancel: () -> Void

    @State private var watchSelected = false
    @State private var showsDetails = false
    @State private var estimate: EstimatedCardioIntensity = .moderate

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                    Image(systemName: "heart.fill")
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.accentText)
                    Text("Connect Heart Rate")
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .accessibilityIdentifier("prehr.title")
                    Text("Use a Bluetooth chest strap or Apple Watch, then start when you see live heart rate.")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        Haptics.selection()
                        withAnimation(.snappy(duration: 0.18)) { showsDetails.toggle() }
                    } label: {
                        Text(showsDetails ? "Hide details" : "Show details...")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.accentText)
                            .frame(minHeight: CadenceTheme.hitTarget, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("prehr.details.toggle")
                    if showsDetails {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Cladiron opens on your Apple Watch by itself. Wait here while it connects; it can take up to a minute.")
                            Text("You can also start an exercise directly in Cladiron on your Apple Watch.")
                            Text("No heart rate arrived from your Apple Watch. Check that it’s on your wrist and unlocked, then tap Check for Live HR.")
                        }
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("prehr.details")
                    }
                }

                VStack(spacing: CadenceTheme.cardSpacing) {
                    if let cardioMode, let intervalSelection {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Workout style")
                                .cadenceFont(.bodySemibold)
                            CardioModeCompactPicker(mode: cardioMode, interval: intervalSelection)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    PreWorkoutHRStrapRow()
                    PreWorkoutHRWatchCard(workoutType: workoutType, watchSelected: $watchSelected)
                }

                PreWorkoutHRIntensityEstimate(
                    workoutType: workoutType,
                    showsIntensityEstimate: showsIntensityEstimate,
                    watchSelected: watchSelected,
                    estimate: $estimate)

                // Keep the Continue action close to the HR sources; the old
                // unbounded spacer left a large blank band above it on tall phones.
                Spacer(minLength: 12).frame(maxHeight: 40)

                PreWorkoutHRActions(
                    workoutType: workoutType,
                    showsIntensityEstimate: showsIntensityEstimate,
                    watchSelected: watchSelected,
                    estimate: $estimate,
                    onContinue: onContinue,
                    onCancel: onCancel)
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.vertical, CadenceTheme.pageBottomInset)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        // The HR gate is part of the workout start sequence — the screen must
        // not auto-lock while the user straps on a monitor (Phase 1c).
        .keepAwake()
    }
}
