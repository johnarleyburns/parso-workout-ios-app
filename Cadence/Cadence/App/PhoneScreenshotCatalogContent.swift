#if DEBUG
import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct PhoneScreenshotCatalogContent: View {
    let screen: PhoneScreenshotScreen
    let fixtures: PhoneScreenshotFixtures
    @Environment(AppSettings.self) var settings
    @Environment(AppModel.self) var model
    @Environment(ActiveWorkoutModel.self) var active
    @Environment(ContributionCoordinator.self) var contributions
    @Environment(\.modelContext) var context

    @ViewBuilder
    var body: some View {
        EmptyView()
    }
}
#endif
