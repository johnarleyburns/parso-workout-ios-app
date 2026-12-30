import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchWorkoutManager {
    var isStrapConnected: Bool { bleState == .connected }

    /// The wrist measures unless a chosen strap is connected and sending.
    var usesWristHeartRate: Bool {
        WatchStrapPolicy.usesWrist(source: hrSource, isStrapConnected: isStrapConnected,
                                   lastStrapReadingAt: lastStrapReadingAt, now: Date())
    }

    /// "Connect strap" on a start page; a second tap goes back to the wrist.
    func toggleStrapOnStartPage() {
        if hrSource == .bluetooth {
            hrSource = .appleWatch
            // `hrSource` is a stored preference SwiftUI does not observe; `bleState` is.
            stopBLE()
        } else {
            hrSource = .bluetooth
            startBLE()
        }
    }

    /// A strap chosen earlier connects while the page is open, before Start.
    func strapPageAppeared() {
        strapPagesShown += 1
        if hrSource == .bluetooth { startBLE() }
    }

    /// Start leaves the page too, and a countdown can come first, so the strap
    /// is only let go when no workout has begun a minute later.
    func strapPageDisappeared() {
        strapPagesShown -= 1
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(60))
            guard let self, WatchStrapPolicy.shouldRelease(
                startPagesShown: self.strapPagesShown,
                isWorkoutRunning: self.isActive || self.isMonitoring) else { return }
            self.stopBLE()
        }
    }

    func switchToSource(_ source: HRSource) {
        hrSource = source
        guard isActive || isMonitoring else { return }
        if source == .appleWatch { ble?.disconnect(); ble = nil; bleState = nil }
        else { startBLE() }
    }

    func startBLE() {
        // The start page may already have connected it.
        guard ble == nil else { return }
        ble = WatchHeartRateBLE { [weak self] event in
            guard let self else { return }
            Task { @MainActor in
                guard self.ble != nil else { return }
                switch event {
                case .connected(let battery):
                    self.bleState = .connected
                    self.lastStrapReadingAt = Date()
                    self.bleBattery = battery
                case .disconnected:
                    self.bleState = .disconnected
                    self.bleBattery = nil
                case .bpm(let value):
                    guard value > 0 else { return }
                    self.lastStrapReadingAt = Date()
                    guard self.isActive || self.isMonitoring else { return }
                    self.noteHeartRate(value, sampleEnd: nil, isStrap: true)
                    self.recordHeartRateSample(value, sampleEnd: nil)
                    self.recordCardioHeartRate(value, sampleEnd: Date())
                    self.relayReading(value, endingAt: nil)
                case .scanning:
                    self.bleState = .scanning
                case .batteryUpdated(let pct):
                    self.bleBattery = pct
                }
            }
        }
        bleState = .scanning
        ble?.start()
    }

    func stopBLE() {
        ble?.disconnect()
        ble = nil
        bleState = nil
    }
}
