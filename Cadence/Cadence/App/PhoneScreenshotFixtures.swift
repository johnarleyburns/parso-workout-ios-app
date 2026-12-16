#if DEBUG
import Foundation
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Holds deterministic fixtures for the full-interface phone catalogue. Every
/// screen is the real SwiftUI view; only its data and binding state are seeded.
@MainActor
final class PhoneScreenshotFixtures {
    func seedCatalogFixturesIfRequested(in context: ModelContext) {
        guard PhoneScreenshotSupport.isCatalogLaunch else { return }
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: "phone.screenshot.catalog.seed.v1") else { return }
        defaults.set(true, forKey: "phone.screenshot.catalog.seed.v1")
    }

    func prepare(screen: PhoneScreenshotScreen, context: ModelContext,
                 settings: AppSettings, active: ActiveWorkoutModel,
                 model: AppModel, contributions: ContributionCoordinator) async {
        _ = (screen, context, settings, active, model, contributions)
    }
}
#endif
