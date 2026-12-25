import Foundation
import SwiftData
import CadenceCore
import CadencePhoneFeatures

/// Shared by both heart rate screens: which source to connect by itself, and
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
