import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    func startHomeRecommendation(_ recommendation: HomeRecommendation) {
        Haptics.selection()
        switch recommendation.choice {
        case .strength(let routine):
            let plan = EditablePlan.from(
                plan: routine.plan,
                ladder: nil,
                unit: settings.unit,
                warmupMinutes: settings.warmupMinutes,
                cooldownMinutes: settings.cooldownMinutes)
            // Start means start: Get Ready or the warm-up, then the workout.
            handleEditorStart(plan)
        case .cardio(let type, let indoor):
            let duration = recommendation.durationMinutes ?? 20
            if !indoor, type.usesGPS {
                startOutdoorWithGoal(type)
            } else {
                let suggestion = CardioSuggestion(
                    type: type,
                    durationMinutes: duration,
                    intensity: .moderate,
                    indoor: indoor,
                    rationale: recommendation.reason,
                    citationIDs: [CitationRegistry.piercy2018PhysicalActivityGuidelines.id])
                launchSuggestedCardio(suggestion)
            }
        case .yoga:
            yogaHomePresented = true
        case .goalAchieved, .browse:
            rootTabSelection.wrappedValue = .progress
        }
    }
}
