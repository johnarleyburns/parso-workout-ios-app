import SwiftUI
import SwiftData
import CadenceCore

/// Pair and manage a Bluetooth heart-rate monitor (FR-4.4, UC-5).
struct HRMSettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    @Query private var savedDevices: [HRMDevice]

    private var hrm: HeartRateMonitor { model.hrm }
    private var defaultDevice: HRMDevice? { savedDevices.first { $0.isDefault } }
    /// True when a scan has completed and found nothing (UC-5 alt 2a).
    @State private var scanTriedEmpty = false
    @State private var showingConnect = false

    var body: some View {
        List {
            Section {
                Button {
                    showingConnect = true
                } label: {
                    Label("Connect heart rate", systemImage: "heart.fill")
                }
                .accessibilityIdentifier("settings.hrm.connect")
            }
            if let device = defaultDevice {
                Section("My Device") {
                    VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                        HStack(spacing: CadenceTheme.rowGap) {
                            Text(device.name).cadenceFont(.bodySemibold)
                            if isConnected(device.id) {
                                Text("Connected").cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.success)
                            } else if isReconnecting(device.id) {
                                Text("Reconnecting…").cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.warning)
                            }
                            Spacer()
                            if let bpm = hrm.currentBPM {
                                Text("\(Int(bpm)) bpm").monospacedDigit()
                                    .accessibilityIdentifier("hrm.bpm")
                            }
                        }
                        HStack {
                            if let error = hrm.connectionError {
                                Label(error, systemImage: "exclamationmark.triangle.fill")
                                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.destructive)
                            } else {
                                Label("Heart Rate Service · 0x180D", systemImage: "heart.fill")
                                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                            }
                            Spacer()
                            if let battery = hrm.battery ?? device.lastBattery {
                                Label("\(battery)%", systemImage: battery <= 10 ? "battery.0" : "battery.75")
                                    .cadenceFont(.caption)
                                    .foregroundStyle(battery <= 10 ? CadenceTheme.destructive : CadenceTheme.textSecondary)
                                    .accessibilityIdentifier("hrm.battery")
                            }
                        }
                        if hrm.criticalBattery {
                            Label("Battery critically low — charge your strap soon.", systemImage: "exclamationmark.triangle.fill")
                                .cadenceFont(.caption).foregroundStyle(CadenceTheme.destructive)
                        }
                        if case .reconnectionFailed = hrm.state {
                            Button("Retry Connection") { hrm.connect(device.id) }
                                .buttonStyle(.borderedProminent)
                                .tint(CadenceTheme.warning)
                        }
                    }
                    .padding(.vertical, 4)
                    Button("Forget Device", role: .destructive) {
                        hrm.disconnect()
                        context.delete(device)
                        try? context.save()
                    }
                    .accessibilityIdentifier("hrm.forget")
                }
            }

            Section {
                if hrm.discovered.isEmpty, scanTriedEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("No heart rate monitors found", systemImage: "heart.slash")
                            .cadenceFont(.bodyMedium)
                        Text("Make sure your chest strap is worn, the electrodes are damp, and the strap is within range. Some straps require you to wet the electrodes before each use.")
                            .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                    }
                    .padding(.vertical, 4)
                }
                ForEach(hrm.discovered) { device in
                    HStack(spacing: CadenceTheme.rowGap) {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(CadenceTheme.accentText)
                            .frame(width: CadenceTheme.rowIconColumn)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            Text(device.name)
                                .cadenceFont(.body)
                            Text("Heart Rate Service · 0x180D")
                                .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                        }
                        Spacer(minLength: 8)
                        Button("Connect") { connect(device) }
                            .buttonStyle(CadenceSecondaryButtonStyle(minHeight: 44))
                            .fixedSize(horizontal: true, vertical: false)
                            .accessibilityIdentifier("hrm.connect.\(device.name)")
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                }
            } header: {
                HStack {
                    Text("Discovered Devices")
                    Spacer()
                    if case .scanning = hrm.state { ProgressView() }
                }
            } footer: {
                if hrm.battery == nil, hrm.discovered.isEmpty {
                    Text("Make sure the strap is awake and the electrodes are damp. Cladiron reconnects to your default device automatically.")
                }
            }

            Section {
                Button("Scan for Devices") {
                    scanTriedEmpty = false
                    hrm.startScanning()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                        scanTriedEmpty = true
                    }
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .accessibilityIdentifier("hrm.scan")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Heart-Rate Monitor")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            scanTriedEmpty = false
            hrm.startScanning()
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                scanTriedEmpty = true
            }
        }
        .onDisappear { hrm.stopScanning() }
        .sheet(isPresented: $showingConnect) {
            HRConnectView(workoutType: nil, showsIntensityEstimate: false) { _, _ in
                showingConnect = false
            }
        }
        .onChange(of: hrm.battery) { _, newValue in
            guard let device = defaultDevice, let battery = newValue else { return }
            device.lastBattery = battery
            device.updatedAt = Date()
            try? context.save()
        }
    }

    private func isConnected(_ id: UUID) -> Bool {
        if case .connected(let cid) = hrm.state { return cid == id }
        return false
    }

    private func isReconnecting(_ id: UUID) -> Bool {
        if case .reconnecting(let cid, _) = hrm.state { return cid == id }
        return false
    }

    private func connect(_ device: DiscoveredHRM) {
        hrm.connect(device.id)
        hrm.rememberDevice(device.id)
        for d in savedDevices { d.isDefault = false }
        if let existing = savedDevices.first(where: { $0.id == device.id }) {
            existing.isDefault = true
            existing.lastConnectedAt = Date()
        } else {
            context.insert(HRMDevice(id: device.id, name: device.name,
                                     isDefault: true, lastConnectedAt: Date()))
        }
        try? context.save()
    }
}
