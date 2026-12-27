import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Heart rate on a start page, right above Start. The switch and the source stay
/// as they were left. A chest strap connects while the page is open. The Watch
/// connects at Start, because opening it begins a workout there; Connect does it
/// earlier, to check it first.
struct HeartRateStartSection: View {
    /// Nil is strength.
    let type: CardioType?

    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Query private var savedDevices: [HRMDevice]
    @AppStorage(HeartRateAutoConnect.key) private var lastSource = ""

    private var strap: HRMDevice? { savedDevices.first { $0.isDefault } }
    private var source: HeartRateAutoConnect.Source {
        HeartRateStart.source(last: HeartRateAutoConnect.Source(rawValue: lastSource), hasSavedStrap: strap != nil,
                              watchAvailable: model.watchAvailable)
    }
    private var isUsable: Bool {
        HeartRateStart.isUsable(source, hasStrap: strap != nil || HeartRateSources.strapConnected(model),
                                watchAvailable: model.watchAvailable)
    }

    var body: some View {
        @Bindable var settings = settings
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Toggle("Use heart rate", isOn: $settings.useHRMonitoring)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .tint(CadenceTheme.accent)
                .frame(minHeight: CadenceTheme.hitTarget)
                .accessibilityIdentifier("heartRate.use")
            if settings.useHRMonitoring {
                CardioSegmentedChoice(
                    options: [.init(value: HeartRateAutoConnect.Source.watch, title: "Apple Watch",
                                    identifier: "heartRate.source.watch"),
                              .init(value: .bluetooth, title: "Chest strap", identifier: "heartRate.source.strap")],
                    selection: Binding(get: { source }, set: { pick($0) }), identifier: "heartRate.source")
                if source == .watch { watchRow } else { strapRows }
            }
            intensity
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: settings.useHRMonitoring) { _, on in
            if on { connectStrapIfChosen() } else { release() }
        }
        .onAppear(perform: connectStrapIfChosen)
    }

    // MARK: Apple Watch

    @ViewBuilder private var watchRow: some View {
        if model.watchAvailable {
            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                let relay = model.watchHRRelay
                let bpm = relay.freshBPM(at: timeline.date)
                let asked = model.heartRateStart.watchRequested || relay.holdsRequest
                HStack(spacing: CadenceTheme.rowGap) {
                    if asked, bpm == nil, relay.isConnecting || model.watchConnectionInProgress {
                        ProgressView().controlSize(.small)
                    }
                    if let bpm {
                        reading(bpm)
                    } else {
                        status(asked ? model.watchHRKnownStatus(now: timeline.date)
                                     : String(localized: "Connects when you start"))
                    }
                    Spacer(minLength: 0)
                    if bpm == nil, !relay.isConnecting { connectButton(connectWatch) }
                }
            }
            if HeartRateStart.shouldShowAlwaysOnTip(watchRequested: model.heartRateStart.watchRequested,
                                                    hasSeenTip: settings.hasSeenAlwaysOnTip) {
                alwaysOnTip
            }
        } else {
            status(String(localized: "Install Cladiron on your Apple Watch"))
        }
    }

    private var alwaysOnTip: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
            Label("Tip: turn on Always-On Display", systemImage: "lightbulb")
                .cadenceFont(.captionSemibold)
            Text("Without Always-On Display, your Apple Watch screen goes dark during long rests or when you lower your wrist, so your heart rate disappears from the wrist until you wake it. Heart rate is still recorded. Turn it on in Watch Settings > Display & Brightness > Always On. Cladiron can't detect this setting, so this tip shows once.")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Got it") { settings.hasSeenAlwaysOnTip = true }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityIdentifier("heartRate.alwaysOnTip.dismiss")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("heartRate.alwaysOnTip")
    }

    private func connectWatch() {
        HeartRateAutoConnect.remember(.watch)
        model.heartRateStart.watchRequested = true
        HeartRateSources.connectWatch(type, model: model)
    }

    // MARK: Chest strap

    @ViewBuilder private var strapRows: some View {
        let connected = HeartRateSources.strapConnected(model)
        HStack(spacing: CadenceTheme.rowGap) {
            if connected, let bpm = model.hrm.currentBPM {
                reading(Int(bpm))
            } else {
                status(strap?.name ?? model.hrm.discovered.first?.name ?? String(localized: "Chest strap"))
            }
            Spacer(minLength: 0)
            if case .connecting = model.hrm.state {
                ProgressView().controlSize(.small)
            } else if !connected {
                connectButton(connectStrap)
            }
        }
        // Any other strap in range stays one tap away.
        ForEach(otherStraps) { other in
            HStack(spacing: CadenceTheme.rowGap) {
                status(other.name)
                Spacer(minLength: 0)
                connectButton { use(other) }
            }
        }
    }

    private var otherStraps: [DiscoveredHRM] {
        guard let shown = strap?.id ?? model.hrm.discovered.first?.id else { return [] }
        return model.hrm.discovered.filter { $0.id != shown }
    }

    private func connectStrap() {
        model.hrm.startScanning()
        if let id = strap?.id {
            model.hrm.connect(id)
        } else if let first = model.hrm.discovered.first {
            use(first)
        }
    }

    private func use(_ found: DiscoveredHRM) {
        HeartRateAutoConnect.remember(.bluetooth)
        HeartRateSources.use(found, saved: savedDevices, model: model, context: context)
    }

    /// The strap used last time connects by itself.
    private func connectStrapIfChosen() {
        guard settings.useHRMonitoring, source == .bluetooth else { return }
        model.hrm.startScanning()
        if !HeartRateSources.strapConnected(model), let id = strap?.id { model.hrm.connect(id) }
    }

    private func pick(_ picked: HeartRateAutoConnect.Source) {
        guard picked != source else { return }
        release()
        HeartRateAutoConnect.remember(picked)
        if picked == .bluetooth {
            model.hrm.startScanning()
            if let id = strap?.id { model.hrm.connect(id) }
        }
    }

    private func release() {
        model.hrm.stopScanning()
        if model.heartRateStart.watchRequested {
            HeartRateSources.stopWatch(model)
            model.heartRateStart.watchRequested = false
        }
        if model.hrm.source == .bluetooth { model.hrm.disconnect() }
    }

    // MARK: Intensity

    @ViewBuilder private var intensity: some View {
        if settings.useHRMonitoring { note("Used if heart rate is unavailable") }
        CardioSegmentedChoice(
            options: [.init(value: EstimatedCardioIntensity.moderate, title: "Moderate",
                            identifier: "heartRate.intensity.moderate"),
                      .init(value: .vigorous, title: "Vigorous", identifier: "heartRate.intensity.vigorous")],
            selection: Binding(
                get: { model.heartRateStart.intensity ?? HeartRateStart.defaultIntensity(for: type) },
                set: { model.heartRateStart.intensity = $0 }),
            identifier: "heartRate.intensity")
        note("The workout's minutes will be credited at this intensity.")
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .cadenceFont(.caption)
            .foregroundStyle(CadenceTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func reading(_ bpm: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(verbatim: "\(bpm)").cadenceFont(.titleMonospaced)
            Text("bpm").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("heartRate.bpm")
    }

    private func status(_ text: String) -> some View {
        Text(verbatim: text)
            .cadenceFont(.caption)
            .foregroundStyle(CadenceTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("heartRate.status")
    }

    private func connectButton(_ action: @escaping () -> Void) -> some View {
        Button("Connect", action: action)
            .buttonStyle(.bordered)
            .accessibilityIdentifier("heartRate.connect")
    }
}

/// Goes on the start page itself, not on the section: a long page removes rows
/// that scroll away, and scrolling must not reset the choice.
private struct HeartRateStartPage: ViewModifier {
    let type: CardioType?
    let isActive: Bool
    @Environment(AppModel.self) private var model
    @State private var page = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { if isActive { model.heartRateStart.open(page: page, type: type) } }
            .onChange(of: type) { _, new in
                guard isActive else { return }
                model.heartRateStart.open(page: page, type: new)
                if model.heartRateStart.watchRequested { HeartRateSources.connectWatch(new, model: model) }
            }
            .onDisappear {
                guard isActive, model.heartRateStart.page == page, !model.heartRateStart.isStarting else { return }
                model.hrm.stopScanning()
                if model.heartRateStart.close(page: page) { HeartRateSources.stopWatch(model) }
            }
    }
}

extension View {
    /// Pages that only schedule or edit pass `isActive: false`.
    func heartRateStartPage(_ type: CardioType?, isActive: Bool = true) -> some View {
        modifier(HeartRateStartPage(type: type, isActive: isActive))
    }
}
