import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Current pre-workout HR state from the observable strap/watch sources.
/// Kept in one helper so the small action leaves agree with the watch card.
@MainActor
private func preWorkoutHRState(model: AppModel,
                               watchSelected: Bool,
                               now: Date = Date()) -> PreWorkoutHRState {
    let hrm = model.hrm
    var strapConnected = false
    if case .connected = hrm.state, hrm.source == .bluetooth { strapConnected = true }
    let watchBPM = model.watchHRRelay.freshBPM(at: now)
    return PreWorkoutHRState(watchBPM: watchBPM,
                             strapConnected: strapConnected,
                             watchRequested: watchSelected,
                             relayBusy: model.watchHRRelay.holdsRequest)
}

/// Bluetooth strap row. Owns the saved-device query and the scanner lifecycle
/// so strap connection/BPM updates cannot invalidate the whole HR gate.
struct PreWorkoutHRStrapRow: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    @Query private var savedDevices: [HRMDevice]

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

    var body: some View {
        HRSourceCard(
            icon: "antenna.radiowaves.left.and.right",
            title: strapName,
            tint: .pink
        ) {
            if let bpm = strapBPM {
                HRValueLabel(bpm: Int(bpm), note: String(localized: "live"), noteColor: .green)
                    .accessibilityIdentifier("prehr.strapBPM")
            } else if strapConnected {
                ProgressView()
            } else {
                Button("Connect") { model.stopWatchWorkout(); connectStrap() }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("prehr.connectStrap")
            }
        }
        .onAppear {
            hrm.startScanning()
            // The strap used last time connects by itself.
            if HeartRateSources.automatic(model: model, savedStrap: defaultDevice) == .bluetooth,
               let id = defaultDevice?.id { hrm.connect(id) }
        }
        .onDisappear { hrm.stopScanning() }
        // Any other strap in range stays one tap away.
        ForEach(otherStraps) { strap in
            HRSourceCard(icon: "antenna.radiowaves.left.and.right", title: strap.name, tint: .pink) {
                Button("Connect") {
                    model.stopWatchWorkout()
                    HeartRateAutoConnect.remember(.bluetooth)
                    HeartRateSources.use(strap, saved: savedDevices, model: model, context: context)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("prehr.connectStrap.other")
            }
        }
    }

    private var otherStraps: [DiscoveredHRM] {
        guard let shown = defaultDevice?.id ?? hrm.discovered.first?.id else { return [] }
        return hrm.discovered.filter { $0.id != shown }
    }

    private func connectStrap() {
        HeartRateAutoConnect.remember(.bluetooth)
        hrm.startScanning()
        if let id = defaultDevice?.id {
            hrm.connect(id)
        } else if let first = hrm.discovered.first {
            HeartRateSources.use(first, saved: savedDevices, model: model, context: context)
        }
    }
}

/// Apple Watch source card. Owns the relay-state observation and the 1 Hz
/// freshness tick that expires a stale BPM; neither touches the parent gate.
struct PreWorkoutHRWatchCard: View {
    let workoutType: CardioType?
    @Binding var watchSelected: Bool

    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @State private var freshnessTick = Date()

    private var hrState: PreWorkoutHRState {
        preWorkoutHRState(model: model, watchSelected: watchSelected, now: freshnessTick)
    }
    private var watchBPM: Int? { model.watchHRRelay.freshBPM(at: freshnessTick) }

    var body: some View {
        Group {
            if model.watchAvailable {
                HRSourceCard(icon: "applewatch", title: String(localized: "Apple Watch"), tint: CadenceTheme.accentText) {
                    // Connects, reconnects or restarts, whichever the link needs.
                    Button("Connect") {
                        HeartRateAutoConnect.remember(.watch)
                        connectWatch()
                    }
                    .buttonStyle(.bordered)
                    .disabled(!PreWorkoutHRPresenter.checkEnabled(hrState))
                    .accessibilityHint("Connects or reconnects heart rate from your Apple Watch")
                    .accessibilityIdentifier("prehr.watch.check")
                }
                HStack(spacing: 8) {
                    if watchBPM == nil, model.watchHRRelay.isConnecting || model.watchConnectionInProgress {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityIdentifier("prehr.watch.spinner")
                    }
                    Text(model.watchHRKnownStatus(now: freshnessTick))
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("prehr.watch.status")
                }
                .padding(.horizontal, CadenceTheme.cardInset)
                .frame(maxWidth: .infinity, alignment: .leading)
                if let watchBPM {
                    HRValueLabel(bpm: watchBPM, note: String(localized: "LIVE · from Apple Watch"), noteColor: .green)
                        .accessibilityIdentifier("prehr.watchBPM")
                }
                if watchSelected {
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
        .onAppear {
            // A connection already in progress (or live) shows its status here too.
            if model.watchHRRelay.isConnecting || model.watchHRRelay.freshBPM != nil { watchSelected = true }
            // The Watch connects by itself when it was used last time.
            if HeartRateSources.automatic(model: model, savedStrap: nil) == .watch { connectWatch() }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                freshnessTick = Date()
            }
        }
    }

    private func connectWatch() {
        watchSelected = true
        // The strap would otherwise keep writing over the Watch's readings.
        if model.hrm.source == .bluetooth { model.hrm.disconnect() }
        if let workoutType { model.startWatchWorkout(type: workoutType) } else { model.startWatchStrength() }
    }
}

/// Optional "No heart rate? Estimate intensity" block. Only this leaf observes
/// strap/relay live state for the condition.
struct PreWorkoutHRIntensityEstimate: View {
    let workoutType: CardioType?
    let showsIntensityEstimate: Bool
    let watchSelected: Bool
    @Binding var estimate: EstimatedCardioIntensity

    @Environment(AppModel.self) private var model

    var body: some View {
        let state = preWorkoutHRState(model: model, watchSelected: watchSelected)
        if showsIntensityEstimate, PreWorkoutHRPresenter.continueAction(state) == .none {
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
    }
}

/// Continue/Cancel actions. Observes live HR only for the button label and
/// the selected source; the parent gate stays observation-free.
struct PreWorkoutHRActions: View {
    let workoutType: CardioType?
    let showsIntensityEstimate: Bool
    let watchSelected: Bool
    @Binding var estimate: EstimatedCardioIntensity
    let onContinue: (_ source: HRSourceChoice, _ estimate: EstimatedCardioIntensity?) -> Void
    let onCancel: () -> Void

    @Environment(AppModel.self) private var model

    var body: some View {
        let state = preWorkoutHRState(model: model, watchSelected: watchSelected)
        VStack(spacing: 12) {
            Button {
                if PreWorkoutHRPresenter.stopsWatchOnContinue(state) {
                    model.stopWatchWorkout(); model.cancelWatchPreflight()
                }
                let source = PreWorkoutHRPresenter.continueAction(state)
                let chosen = source == .none && showsIntensityEstimate ? estimate : nil
                onContinue(HRSourceChoice(source), chosen)
            } label: {
                Text(PreWorkoutHRPresenter.continueLabel(state))
                    .cadenceFont(.bodySemibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadencePrimaryButtonStyle())
            .disabled(!PreWorkoutHRPresenter.continueEnabled(state))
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
}

/// A labeled HR source row: the name starts on the page title's edge, then its
/// icon, with a value or control on the right.
private struct HRSourceCard<Trailing: View>: View {
    let icon: String
    let title: String
    var tint: Color = .pink
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            Text(title).cadenceFont(.bodySemibold)
            Image(systemName: icon).cadenceFont(.title).foregroundStyle(tint)
                .accessibilityHidden(true)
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
