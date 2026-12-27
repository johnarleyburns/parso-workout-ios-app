import Foundation
import SwiftData
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Shared by the start pages and Heart rate: which source to connect by itself, and
/// remembering the strap someone picks.
@MainActor
enum HeartRateSources {
    /// The source used last time, unless heart rate is already live or on its way.
    static func automatic(model: AppModel, savedStrap: HRMDevice?, canStartWatch: Bool = true) -> HeartRateAutoConnect.Source? {
        var strapConnected = false
        if case .connected = model.hrm.state, model.hrm.source == .bluetooth { strapConnected = true }
        return HeartRateAutoConnect.choice(
            last: HeartRateAutoConnect.last(), hasSavedStrap: savedStrap != nil,
            watchAvailable: model.watchAvailable && canStartWatch, strapConnected: strapConnected,
            watchBusy: model.watchHRRelay.holdsRequest || model.watchHRRelay.isConnecting
                || model.watchHRRelay.freshBPM != nil)
    }

    static func defaultStrap(in context: ModelContext) -> HRMDevice? {
        try? context.fetch(FetchDescriptor<HRMDevice>(predicate: #Predicate { $0.isDefault })).first
    }

    static func strapConnected(_ model: AppModel) -> Bool {
        if case .connected = model.hrm.state, model.hrm.source == .bluetooth { return true }
        return false
    }

    /// Opens the Watch workout that sends heart rate. A nil type is strength.
    static func connectWatch(_ type: CardioType?, model: AppModel) {
        // The strap would otherwise keep writing over the Watch's readings.
        if model.hrm.source == .bluetooth { model.hrm.disconnect() }
        if let type { model.startWatchWorkout(type: type) } else { model.startWatchStrength() }
    }

    static func stopWatch(_ model: AppModel) {
        model.stopWatchWorkout()
        model.cancelWatchPreflight()
    }

    /// Runs when a workout starts, with or without a start page before it.
    /// Connects the source used last. The intensity is credited when no reading arrives.
    static func start(_ type: CardioType?, model: AppModel, settings: AppSettings,
                      context: ModelContext) -> (captureHR: Bool, estimate: EstimatedCardioIntensity) {
        let watchRunning = model.watchHRRelay.holdsRequest || model.heartRateStart.watchRequested
        let intensity = model.heartRateStart.take(for: type)
        let strap = defaultStrap(in: context)
        let source = HeartRateStart.source(last: HeartRateAutoConnect.last(), hasSavedStrap: strap != nil,
                                           watchAvailable: model.watchAvailable)
        let usable = HeartRateStart.isUsable(source, hasStrap: strap != nil || strapConnected(model),
                                             watchAvailable: model.watchAvailable)
        guard settings.useHRMonitoring, usable else {
            if watchRunning { stopWatch(model) }
            model.hrm.stopScanning()
            if model.hrm.source == .bluetooth { model.hrm.disconnect() }
            return (false, intensity)
        }
        switch source {
        case .watch:
            model.hrm.stopScanning()
            connectWatch(type, model: model)
        case .bluetooth:
            if watchRunning { stopWatch(model) }
            if strapConnected(model) { model.hrm.stopScanning() } else if let id = strap?.id { model.hrm.connect(id) }
        }
        return (true, intensity)
    }

    /// Connects the strap someone chose and makes it the one used next time.
    static func use(_ strap: DiscoveredHRM, saved: [HRMDevice], model: AppModel, context: ModelContext) {
        model.hrm.connect(strap.id)
        for device in saved { device.isDefault = false }
        if let existing = saved.first(where: { $0.id == strap.id }) {
            existing.isDefault = true
            existing.lastConnectedAt = Date()
        } else {
            context.insert(HRMDevice(id: strap.id, name: strap.name, isDefault: true, lastConnectedAt: Date()))
        }
        try? context.save()
    }
}
