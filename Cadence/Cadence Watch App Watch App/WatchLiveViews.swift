import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

// MARK: - Live HR + Settings views

struct LiveHRView: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                WatchMetricText(text: bpmText)
                    .foregroundStyle(zoneColor)
                Text(zoneLabel)
                    .font(WatchType.bodyBold)
                    .foregroundStyle(zoneColor)
                    .multilineTextAlignment(.center)
                HStack(spacing: 3) {
                    ForEach(1...5, id: \.self) { z in
                        Capsule()
                            .fill(z <= zone ? zoneColor : Color.white.opacity(0.2))
                            .frame(maxWidth: .infinity, minHeight: 6)
                    }
                }
                .frame(height: 6)
                .accessibilityHidden(true)
                if watchManager.isMonitoring || watchManager.isActive {
                    Button("Stop") { watchManager.stopWorkout(save: false) }
                        .buttonStyle(WatchPillStyle(kind: .secondary))
                } else {
                    Button("Start monitoring") { watchManager.startMonitoringSession() }
                        .buttonStyle(WatchPillStyle(kind: .primary))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
            .padding(.top, 8)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("Live HR")
    }

    private var bpmText: String {
        WorkoutLayoutPolicy.pulseText(watchManager.currentBPM)
    }

    private var zone: Int {
        guard let bpm = watchManager.currentBPM, bpm > 0 else { return 0 }
        let pct = bpm / (220.0 - 30)
        switch pct {
        case ..<0.60: return 1
        case ..<0.70: return 2
        case ..<0.80: return 3
        case ..<0.90: return 4
        default: return 5
        }
    }

    private var zoneLabel: String {
        switch zone {
        case 1: "Z1 / Recovery"
        case 2: "Z2 / Endurance"
        case 3: "Z3 / Tempo"
        case 4: "Z4 / Threshold"
        case 5: "Z5 / Max"
        default: "--"
        }
    }

    private var zoneColor: Color {
        switch zone {
        case 1: .cyan
        case 2: .green
        case 3: .yellow
        case 4: .orange
        case 5: .red
        default: .secondary
        }
    }
}

struct HRSettingsView: View {
    @Environment(WatchWorkoutManager.self) private var watchManager

    var body: some View {
        List {
            Section("Heart Rate Source") {
                ForEach(HRSource.allCases, id: \.self) { source in
                    Button {
                        watchManager.hrSource = source
                        watchManager.switchToSource(source)
                    } label: {
                        HStack {
                            Label(source.displayName, systemImage: source.symbol)
                            Spacer()
                            if watchManager.hrSource == source {
                                Image(systemName: "checkmark").foregroundStyle(.green)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            if watchManager.hrSource == .bluetooth {
                Section("Chest Strap Status") {
                    HStack {
                        Circle().fill(bleColor).frame(width: 8, height: 8)
                        Text(bleText).font(WatchType.caption)
                    }
                    if let b = watchManager.bleBattery {
                        Label("Battery: \(b)%", systemImage: batterySymbol(for: b))
                            .font(WatchType.caption)
                    }
                }
            }
            Section {
                Button("Request HealthKit Access") {
                    Task { _ = await watchManager.requestWorkoutAuthorization() }
                }
            }
        }
        .navigationTitle("Settings")
    }

    private func batterySymbol(for level: Int) -> String {
        switch level {
        case ..<20: "battery.0percent"
        case ..<45: "battery.25percent"
        case ..<70: "battery.50percent"
        case ..<90: "battery.75percent"
        default: "battery.100percent"
        }
    }

    private var bleColor: Color {
        guard let state = watchManager.bleState else { return .secondary }
        switch state {
        case .scanning: return .blue
        case .connected: return .green
        case .disconnected: return .orange
        }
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
        Label(text, systemImage: "heart.fill")
            .font(WatchType.body.monospacedDigit())
            .foregroundStyle(.white)
            .accessibilityLabel(display.hasSample
                ? Text("Heart rate \(display.valueText) beats per minute" + (zoneCode.map { ", zone \($0)" } ?? ""))
                : Text("Heart rate unavailable"))
            .accessibilityIdentifier("watchLiveHeartRateBadge")
    }
}
