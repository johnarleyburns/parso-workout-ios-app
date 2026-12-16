import SwiftUI
import SwiftData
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
struct PreWorkoutHRView: View {
    let workoutType: CardioType?
    var showsIntensityEstimate = false
    /// When present, lets the same gate also choose Steady State vs Intervals
    /// for cardio types whose setup screen has no separate mode step.
    var cardioMode: Binding<CardioTrainingMode>? = nil
    var intervalSelection: Binding<CardioIntervalSelection>? = nil
    let onContinue: (_ source: HRSourceChoice, _ estimate: EstimatedCardioIntensity?) -> Void
    let onCancel: () -> Void

    @Environment(AppModel.self) private var model
    @Query private var savedDevices: [HRMDevice]
    @State private var watchSelected = false
    @State private var freshnessTick = Date()
    @State private var settings = AppSettings()
    @State private var estimate: EstimatedCardioIntensity = .moderate

    private var hrm: HeartRateMonitor { model.hrm }
    private var defaultDevice: HRMDevice? { savedDevices.first { $0.isDefault } }

    private var strapConnected: Bool {
        if case .connected = hrm.state, hrm.source == .bluetooth { return true }
        return false
    }
    private var strapName: String {
        defaultDevice?.name ?? hrm.discovered.first?.name ?? String(localized: "Chest strap")
    }
    private var strapBPM: Double? {
        strapConnected ? hrm.currentBPM : nil
    }
    private var watchBPM: Int? { model.watchHRRelay.freshBPM(at: freshnessTick) }

    /// The pure, headless-tested state the Continue/Check buttons render from
    /// (field test 2026-08-20 issue 6). `watchRequested` is this view's
    /// `watchSelected`; `relayBusy` is the mid-connection relay states.
    private var hrState: PreWorkoutHRState {
        let relay = model.watchHRRelay.state
        var busy = false
        if case .launchingWatchApp = relay { busy = true }
        if case .connecting = relay { busy = true }
        if case .waitingForSample = relay { busy = true }
        return PreWorkoutHRState(watchBPM: watchBPM,
                                 strapConnected: strapConnected,
                                 watchRequested: watchSelected,
                                 relayBusy: busy)
    }

    private var watchStatus: String {
        if case .live = model.watchHRRelay.state, watchBPM == nil {
            return String(localized: "No recent heart rate from Apple Watch · tap Check for Live HR")
        }
        return model.watchConnectionStatus
    }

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
                strapRow
                if model.watchAvailable {
                    HRSourceCard(icon: "applewatch", title: String(localized: "Apple Watch"), tint: CadenceTheme.accentText) {
                        Button(watchSelected ? "Check for Live HR" : "Check for Live HR") {
                            watchSelected = true
                            if let workoutType { model.startWatchWorkout(type: workoutType) } else { model.startWatchStrength() }
                        }
                        .buttonStyle(.bordered)
                        .disabled(!PreWorkoutHRPresenter.checkEnabled(hrState))
                            .accessibilityIdentifier("prehr.watch.check")
                    }
                    if watchSelected {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Cladiron opens on your Apple Watch by itself. Wait here while it connects; it can take up to a minute.")
                            Text("You can also start an exercise directly in Cladiron on your Apple Watch.")
                        }
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("prehr.watch.instructions")
                        if PreWorkoutHRPresenter.shouldShowAlwaysOnTip(watchRequested: watchSelected,
                                                                      hasSeenTip: settings.hasSeenAlwaysOnTip) {
                            VStack(alignment: .leading, spacing: 6) {
                                Label("Tip: turn on Always-On Display", systemImage: "lightbulb")
                                    .cadenceFont(.captionSemibold)
                                Text("Without Always-On Display, your Apple Watch screen goes dark during long rests or when you lower your wrist, so your heart rate disappears from the wrist until you wake it. Heart rate is still recorded. Turn it on in Watch Settings > Display & Brightness > Always On. Cladiron can't detect this setting, so this tip shows once.")
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                Button("Got it") { settings.hasSeenAlwaysOnTip = true }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .accessibilityIdentifier("prehr.watch.alwaysOnTip.dismiss")
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("prehr.watch.alwaysOnTip")
                        }
                        if model.watchHRConnection.identity != nil {
                            Text(model.watchHRStatusText)
                                .cadenceFont(.captionSemibold)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityIdentifier("prehr.watch.linkStatus")
                            Button("Reconnect Apple Watch HR") { model.reconnectWatchHR() }
                                .buttonStyle(.bordered)
                                .accessibilityHint("Asks your Apple Watch which workout it is running and repairs the connection without starting a second workout")
                                .accessibilityIdentifier("prehr.watch.reconnect")
                        }
                        if model.watchConnectionInProgress {
                            HStack(spacing: 8) {
                                ProgressView()
                                    .controlSize(.small)
                                    .accessibilityIdentifier("prehr.watch.spinner")
                                Text(watchStatus)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .accessibilityIdentifier("prehr.watch.status")
                            }
                        }
                        if let watchBPM {
                            HRValueLabel(bpm: watchBPM, note: "LIVE · from Apple Watch", noteColor: .green)
                                .accessibilityIdentifier("prehr.watchBPM")
                        } else if !model.watchConnectionInProgress {
                            Text(watchStatus).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                                .accessibilityIdentifier("prehr.watch.status")
                        }
                    }
                } else {
                    HRSourceCard(icon: "applewatch.slash", title: String(localized: "Apple Watch unavailable"), tint: CadenceTheme.textSecondary) {
                        Text("Install Cladiron on your Apple Watch")
                            .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("prehr.watch.unavailable")
                    }
                }
            }

            if showsIntensityEstimate,
               PreWorkoutHRPresenter.continueAction(hrState) == .none {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No heart rate? Estimate intensity")
                        .cadenceFont(.bodySemibold)
                    Picker("Estimate intensity", selection: $estimate) {
                        ForEach(EstimatedCardioIntensity.allCases) { intensity in
                            Text(intensity.displayName).tag(intensity)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("prehr.estimateIntensity")
                    Text("The workout's minutes will be credited at this intensity.")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
            }

            // Keep the Continue action close to the HR sources; the old
            // unbounded spacer left a large blank band above it on tall phones.
            Spacer(minLength: 12).frame(maxHeight: 40)

            VStack(spacing: 12) {
                Button {
                    if watchBPM == nil { model.stopWatchWorkout(); model.cancelWatchPreflight() }
                    let source = PreWorkoutHRPresenter.continueAction(hrState)
                    let chosen = source == .none && showsIntensityEstimate ? estimate : nil
                    onContinue(HRSourceChoice(source), chosen)
                } label: {
                    Text(PreWorkoutHRPresenter.continueLabel(hrState))
                        .cadenceFont(.bodySemibold)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle())
                .disabled(!PreWorkoutHRPresenter.continueEnabled(hrState))
                .accessibilityIdentifier("prehr.start")

                Button {
                    model.stopWatchWorkout()
                    model.cancelWatchPreflight()
                    onCancel()
                } label: {
                    Text("Cancel")
                        .cadenceFont(.bodySemibold)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .accessibilityIdentifier("prehr.cancel")
            }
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
        .onAppear {
            hrm.startScanning()
            if let id = defaultDevice?.id { hrm.connect(id) }
        }
        .onDisappear { hrm.stopScanning() }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                freshnessTick = Date()
            }
        }
    }

    // MARK: Rows

    private var strapRow: some View {
        HRSourceCard(
            icon: "antenna.radiowaves.left.and.right",
            title: strapName,
            tint: .pink
        ) {
            if let bpm = strapBPM {
                HRValueLabel(bpm: Int(bpm), note: "live", noteColor: .green)
                    .accessibilityIdentifier("prehr.strapBPM")
            } else if strapConnected {
                ProgressView()
            } else {
                Button("Connect") { model.stopWatchWorkout(); connectStrap() }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("prehr.connectStrap")
            }
        }
    }

    // MARK: Helpers

    private func connectStrap() {
        hrm.startScanning()
        if let first = hrm.discovered.first {
            hrm.connect(first.id)
            hrm.rememberDevice(first.id)
        }
    }

}

/// A labeled HR source row (icon + title on the left, a value/control on the right).
private struct HRSourceCard<Trailing: View>: View {
    let icon: String
    let title: String
    var tint: Color = .pink
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).cadenceFont(.title).foregroundStyle(tint).frame(width: 32)
            Text(title).cadenceFont(.bodySemibold)
            Spacer()
            trailing()
        }
        .padding(CadenceTheme.cardInset)
        .background(CadenceTheme.surface,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
    }
}

/// "♥ 132 bpm · live" style readout.
private struct HRValueLabel: View {
    let bpm: Int
    let note: String
    var noteColor: Color = CadenceTheme.textSecondary

    var body: some View {
        HStack(spacing: 6) {
            Text("\(bpm)").cadenceFont(.titleMonospaced)
            Text("bpm").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            Text("· \(note)").cadenceFont(.caption).foregroundStyle(noteColor)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(bpm) beats per minute, \(note)")
    }
}
