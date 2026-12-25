import SwiftUI

/// Pick the cadence and power sensors that join outdoor rides on iPhone.
struct BikeSensorsView: View {
    private let monitor = BikeSensorMonitor.shared

    var body: some View {
        List {
            if !monitor.remembered.isEmpty {
                Section("Your sensors") {
                    ForEach(monitor.remembered) { sensor in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(verbatim: sensor.name).cadenceFont(.bodySemibold)
                                Spacer(minLength: 8)
                                Text(monitor.connected.contains(sensor.id) ? "Connected" : "Not connected")
                                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                            }
                            Button("Forget", role: .destructive) { monitor.forget(sensor.id) }
                        }
                    }
                    if let reading = monitor.current {
                        Text(verbatim: [reading.cadence.map { "\(Int($0.rounded())) rpm" }, reading.power.map { "\(Int($0.rounded())) W" }]
                            .compactMap { $0 }.joined(separator: " · "))
                            .monospacedDigit()
                    }
                }
            }
            Section {
                ForEach(monitor.found.filter { item in !monitor.remembered.contains { $0.id == item.id } }) { sensor in
                    Button { monitor.add(sensor) } label: { Label(sensor.name, systemImage: "plus.circle") }
                        .accessibilityIdentifier("bikeSensors.add")
                }
                if monitor.isUnavailable {
                    Text("Turn on Bluetooth and allow it for Cladiron to find sensors.").foregroundStyle(CadenceTheme.warning)
                } else {
                    HStack(spacing: 10) { ProgressView(); Text("Looking for sensors…") }
                }
            } header: {
                Text("Nearby")
            } footer: {
                Text("Turn the pedals to wake a sensor. Cadence and power sensors with Bluetooth work, and the ones you add join every outdoor ride recorded on iPhone. On Apple Watch, pair sensors in the Watch's Bluetooth settings instead.")
            }
        }
        .cadenceFont(.body)
        .navigationTitle("Bike sensors")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { monitor.startScanning() }
        .onDisappear { monitor.stopScanning() }
        .accessibilityIdentifier("bikeSensors")
    }
}
