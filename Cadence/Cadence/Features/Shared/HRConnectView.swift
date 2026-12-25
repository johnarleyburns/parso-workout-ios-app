import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Connect heart rate (SPEC §4.9 `HRConnect`): Apple Watch live HR, a Bluetooth
/// chest strap (0x180D) with Connected state, the nearby devices list, the
/// estimate-intensity fallback, and Done. Reuses the existing HRM model,
/// `PreWorkoutHRPresenter` decisions, and Watch relay state.
struct HRConnectView: View {
    let workoutType: CardioType?
    var showsIntensityEstimate = true
    /// Strength has no cardio watch-workout type, so its options sheet starts
    /// the Watch strength HR session instead. Yoga/Settings leave this false.
    var startsStrengthWatch = false
    let onDone: (_ hasLiveHR: Bool, _ estimate: EstimatedCardioIntensity?) -> Void

    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    @Query private var savedDevices: [HRMDevice]
    @State private var showsEstimatePicker = false
    @State private var estimate: EstimatedCardioIntensity = .moderate

    private var hrm: HeartRateMonitor { model.hrm }
    private var defaultDevice: HRMDevice? { savedDevices.first { $0.isDefault } }
    private var strapConnected: Bool {
        if case .connected = hrm.state, hrm.source == .bluetooth { return true }
        return false
    }
    private func watchBPM(at date: Date) -> Int? {
        guard model.watchAvailable else { return nil }
        return model.watchHRRelay.freshBPM(at: date)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Heart rate")
                            .cadenceFont(.screenTitle)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("hrConnect.title")
                        Text("Connect a sensor for zones and effort")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    // Same edge as the sensor names inside the card below.
                    .padding(.horizontal, CadenceTheme.cardInset)
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        sourcesCard(at: context.date)
                    }
                    if !discoveredDevices.isEmpty {
                        nearbySection
                    }
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        if showsEstimateRow(at: context.date) {
                            estimateSection
                        }
                    }
                    Spacer(minLength: 12).frame(maxHeight: 40)
                    CadencePrimaryButton(title: "Done", tint: CadenceTheme.accent) {
                        finish()
                    }
                    .accessibilityIdentifier("hrConnect.done")
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(CadenceTheme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
        .onAppear {
            hrm.startScanning()
            // The source used last time connects by itself; tapping another switches.
            switch automaticSource {
            case .watch: requestWatchHR()
            case .bluetooth: if let id = defaultDevice?.id { hrm.connect(id) }
            case nil: break
            }
        }
        .onDisappear { hrm.stopScanning() }
        .accessibilityIdentifier("hrConnect.screen")
    }

    private func sourcesCard(at date: Date) -> some View {
        let currentBPM = watchBPM(at: date)
        return RedesignGroupedCard {
            VStack(spacing: 0) {
                Button {
                    HeartRateAutoConnect.remember(.watch)
                    requestWatchHR()
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Apple Watch")
                                .cadenceFont(.bodyMedium)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            if let bpm = currentBPM {
                                Text(verbatim: "\(bpm) bpm")
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .accessibilityIdentifier("hrConnect.watchBPM")
                            }
                        }
                        Circle()
                            .fill(currentBPM != nil ? CadenceTheme.success : CadenceTheme.textTertiary)
                            .frame(width: 10, height: 10)
                            .accessibilityHidden(true)
                        Spacer(minLength: 8)
                        Text(verbatim: RedesignHRConnectPresenter.appleWatchStatus(
                            available: model.watchAvailable, bpm: currentBPM,
                            connecting: model.watchHRRelay.isConnecting))
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                        Image(systemName: "chevron.right")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("hrConnect.appleWatch")
                Divider().overlay(CadenceTheme.separator)
                Button {
                    connectDefaultStrap()
                } label: {
                    HStack(spacing: 12) {
                        Text(verbatim: defaultDevice?.name ?? String(localized: "Chest strap"))
                            .cadenceFont(.bodyMedium)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Circle()
                            .fill(strapConnected ? CadenceTheme.success : CadenceTheme.textTertiary)
                            .frame(width: 10, height: 10)
                            .accessibilityHidden(true)
                        Spacer(minLength: 8)
                        Text(verbatim: RedesignHRConnectPresenter.chestStrapStatus(
                            connected: strapConnected))
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                        Image(systemName: "chevron.right")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("hrConnect.chestStrap")
            }
        }
    }

    private var discoveredDevices: [DiscoveredHRM] {
        hrm.discovered.filter { device in
            guard let id = defaultDevice?.id, strapConnected else { return true }
            return device.id != id
        }
    }

    private var nearbySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            CadenceSectionLabel("Nearby")
            RedesignGroupedCard {
                ForEach(Array(discoveredDevices.enumerated()), id: \.element.id) { index, device in
                    Button {
                        connect(device)
                    } label: {
                        HStack(spacing: 8) {
                            Text(verbatim: device.name)
                                .cadenceFont(.bodyMedium)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 8)
                            Text("Connect")
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textSecondary)
                            Image(systemName: "chevron.right")
                                .cadenceFont(.captionSemibold)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, CadenceTheme.cardInset)
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("hrConnect.nearby.\(device.id.uuidString)")
                    if index < discoveredDevices.count - 1 {
                        Divider().overlay(CadenceTheme.separator)
                    }
                }
            }
        }
    }

    private func showsEstimateRow(at date: Date) -> Bool {
        RedesignHRConnectPresenter.showsEstimate(
            watchBPM: watchBPM(at: date), strapConnected: strapConnected,
            allowsEstimate: showsIntensityEstimate)
    }

    @ViewBuilder
    private var estimateSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            RedesignGroupedCard {
                RedesignValueRow(
                    title: "No heart rate? Estimate intensity",
                    value: showsEstimatePicker ? estimate.displayName : nil,
                    identifier: "hrConnect.estimate") {
                        showsEstimatePicker.toggle()
                    }
            }
            if showsEstimatePicker {
                Picker("Estimate intensity", selection: $estimate) {
                    ForEach(EstimatedCardioIntensity.allCases) { intensity in
                        Text(intensity.displayName).tag(intensity)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("hrConnect.estimateIntensity")
                Text("The workout's minutes will be credited at this intensity.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func requestWatchHR() {
        guard model.watchAvailable else { return }
        if canStartWatch, hrm.source == .bluetooth { hrm.disconnect() }
        if let workoutType {
            model.startWatchWorkout(type: workoutType)
        } else if startsStrengthWatch {
            model.startWatchStrength()
        }
    }

    private var canStartWatch: Bool { workoutType != nil || startsStrengthWatch }

    private var automaticSource: HeartRateAutoConnect.Source? {
        HeartRateSources.automatic(model: model, savedStrap: defaultDevice, canStartWatch: canStartWatch)
    }

    private func connectDefaultStrap() {
        if let id = defaultDevice?.id {
            HeartRateAutoConnect.remember(.bluetooth)
            hrm.connect(id)
        } else if let first = hrm.discovered.first {
            connect(first)
        } else {
            hrm.startScanning()
        }
    }

    private func connect(_ device: DiscoveredHRM) {
        HeartRateAutoConnect.remember(.bluetooth)
        HeartRateSources.use(device, saved: savedDevices, model: model, context: context)
    }

    private func finish() {
        let currentBPM = watchBPM(at: Date())
        // Connecting or briefly quiet: leave the Watch running; its readings join the
        // workout as soon as they arrive. Only drop a request
        // that failed, and never the Watch of a workout already under way.
        let watchConnecting = model.watchHRRelay.holdsRequest
        if currentBPM == nil, !watchConnecting, model.currentPhoneWorkoutSessionID == nil {
            model.stopWatchWorkout()
            model.cancelWatchPreflight()
        }
        hrm.stopScanning()
        let hasLiveHR = currentBPM != nil || strapConnected || watchConnecting
        let chosen = (!hasLiveHR && showsEstimatePicker) ? estimate : nil
        onDone(hasLiveHR, chosen)
    }
}
