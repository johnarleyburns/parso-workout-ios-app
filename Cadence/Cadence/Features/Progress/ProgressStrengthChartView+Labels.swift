import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ProgressStrengthChartView {
    func displayName(for exercise: String) -> String {
        if exercise == StrengthProgress.totalSeriesName {
            return String(localized: "Powerlifting total")
        }
        return exercise.localizedExerciseName
    }

    func seriesColor(for exercise: String) -> Color {
        let colors: [Color] = [CadenceTheme.accent, CadenceTheme.link,
                               CadenceTheme.attention, .purple]
        let index = data.allSeries.firstIndex { $0.exercise == exercise } ?? 0
        return colors[index % colors.count]
    }
}
