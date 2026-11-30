import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Strength and Cardio are no longer tab-bar items. The Home overflow menu asks
/// this presenter to open the week surface, and RootTabView shows it as a sheet.
enum WeekSurface: String, Identifiable {
    case strength, cardio

    var id: String { rawValue }
}

@MainActor
@Observable
final class WeekSurfacePresenter {
    var surface: WeekSurface?

    func open(_ surface: WeekSurface) {
        self.surface = surface
    }
}

struct WeekSurfaceView: View {
    let surface: WeekSurface

    var body: some View {
        // StrengthView/CardioWeekView already own the NavigationStack the
        // external path binding needs. Wrapping them in a second stack here
        // crashes on presentation and leaves two competing navigation bars.
        switch surface {
        case .strength: StrengthView()
        case .cardio: CardioWeekView()
        }
    }
}
