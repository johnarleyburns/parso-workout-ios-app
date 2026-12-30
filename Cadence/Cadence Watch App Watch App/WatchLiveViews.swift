import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

// MARK: - Live HR + Settings views

struct LiveHRView: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var watchSettings
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    private var bpmText: String {
        LiveHeartRateDisplay(bpm: watchManager.currentBPM).valueText
    }

    private var zone: Int? {
        guard let bpm = watchManager.currentBPM, bpm > 0 else { return nil }
        return CardioMath.hrZone(bpm: bpm, maxHR: CardioMath.defaultMaxHR(age: watchSettings.userAge))
    }

    private var samples: [HRSamplePoint] {
        #if DEBUG
        if WatchScreenshotSupport.isCatalogAutoLaunch || WatchScreenshotSupport.isScreenshotLaunch {
            let live = watchManager.currentHRSamplesForSummary
            if !live.isEmpty { return live }
            return WatchScreenshotData.hrSamples(duration: 120, base: 142)
        }
        #endif
        return watchManager.currentHRSamplesForSummary
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 4) {
                WatchMetricText(text: bpmText, baseSize: 42)
                    .foregroundStyle(zone == nil ? WatchTone.secondary : WatchTone.heart)
                    .grayWhenHeartRateIsOld()
                    .accessibilityLabel(Text("Heart rate \(bpmText) beats per minute"))
                    .accessibilityIdentifier("watchLiveHR.bpm")
                Text("BPM · Zone \(zone.map(String.init) ?? "—")")
                    .watchBodyBold()
                    .foregroundStyle(WatchTone.primary)
                    .accessibilityIdentifier("watchLiveHR.zone")
                if !isLuminanceReduced {
                    WatchLiveHeartChart(
                        samples: samples,
                        profile: watchSettings.resolvedCardioIntensityProfile,
                        height: 74)
                        .padding(.horizontal, 2)
                }
                if watchManager.isMonitoring || watchManager.isActive {
                    Button {
                        WatchHaptics.tap()
                        watchManager.stopWorkout(save: false)
                    } label: {
                        Text("Stop")
                            .watchBodyBold()
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Capsule().fill(WatchTone.surface))
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watchLiveHR.stop")
                } else {
                    Button("Start monitoring") { watchManager.startMonitoringSession() }
                        .buttonStyle(WatchPillStyle(kind: .primary))
                        .accessibilityIdentifier("watchLiveHR.start")
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchLiveHR.dismiss")
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
            .padding(.top, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Live HR")
    }
}

/// Cladiron Watch v4 screen 086 — heart-rate source selection and health access.
struct HRSettingsView: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(HRSource.allCases, id: \.self) { source in
                    let selected = watchManager.hrSource == source
                    Button {
                        WatchHaptics.tap()
                        watchManager.hrSource = source
                        watchManager.switchToSource(source)
                    } label: {
                        WatchTitleSubtitleCard(
                            title: source.displayName,
                            fill: selected ? WatchTone.accentSoft : WatchTone.surface,
                            showsCheck: selected,
                            titleColor: selected ? WatchTone.accent : WatchTone.primary
)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("watchHRSettings.source.\(source.rawValue)")
                }
                if watchManager.hrSource == .bluetooth {
                    WatchTitleSubtitleCard(
                        title: String(localized: "Chest Strap Status"),
                        subtitle: batteryDetail.isEmpty ? bleText : "\(bleText) · \(batteryDetail)")
                        .accessibilityIdentifier("watchHRSettings.bleStatus")
                }
                NavigationLink {
                    WatchHealthAccessView()
                } label: {
                    WatchTitleSubtitleCard(title: String(localized: "Health access"), showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchHRSettings.healthAccess")
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchHRSettings.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Heart source")
    }

    private var batteryDetail: String {
        watchManager.bleBattery.map { "\($0)%" } ?? ""
    }

    private var bleText: String {
        guard let state = watchManager.bleState else { return String(localized: "Not active") }
        switch state {
        case .scanning: return String(localized: "Scanning...")
        case .connected: return String(localized: "Connected")
        case .disconnected: return String(localized: "Disconnected")
        }
    }
}

extension CardioType {
    func toCardioKind() -> WorkoutConfigurationSpec.CardioKind {
        switch self {
        case .run: return .run
        case .walk: return .walk
        case .cycle: return .cycle
        case .swim: return .swim
        case .hiit: return .hiit
        case .boxing: return .boxing
        case .rowing: return .rowing
        case .elliptical: return .elliptical
        case .stairClimber: return .stairClimber
        case .dance: return .dance
        case .other: return .other
        }
    }
}

/// Compact live-HR readout for warm-up and cool-down. Reads the existing
/// `WatchWorkoutManager.currentBPM`; adds no query, timer, or session.
struct WatchLiveHeartRateBadge: View {
    let bpm: Double?
    var zoneCode: String? = nil

    var body: some View {
        let display = LiveHeartRateDisplay(bpm: bpm)
        let text = display.hasSample
            ? "\(display.valueText) BPM" + (zoneCode.map { " · \($0)" } ?? "")
            : "-- BPM"
        HStack(spacing: 4) {
            Image(systemName: "heart.fill")
                .foregroundStyle(WatchTone.heart)
            Text(verbatim: text)
                .foregroundStyle(WatchTone.primary)
        }
        .watchBodySemiboldMonospaced()
        .grayWhenHeartRateIsOld()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(display.hasSample
            ? Text("Heart rate \(display.valueText) beats per minute" + (zoneCode.map { ", zone \($0)" } ?? ""))
            : Text("Heart rate unavailable"))
        .accessibilityIdentifier("watchLiveHeartRateBadge")
    }
}
