import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Wiring for the dismissible Strength suggestion preview. All transitions
/// live in `SuggestedStrengthPreviewState`; this only performs its effects.
extension HomeView {
    /// A recommended lift or cardio workout opens as the workout itself: the plan
    /// with its reasons, or the cardio start page. Nothing sits in between. Yoga
    /// and rest days have no such page and keep their short description.
    func preview(for recommendation: HomeRecommendation) -> (() -> Void)? {
        switch recommendation.choice {
        case .strength(let routine):
            return {
                var plan = EditablePlan.from(plan: routine.plan, ladder: nil, unit: settings.unit,
                                             warmupMinutes: settings.warmupMinutes,
                                             cooldownMinutes: settings.cooldownMinutes)
                plan.recommendationRationale = SuggestedWorkoutRationale(whyWorkout: recommendation.reason, exercises: [])
                suggestedStrengthPreview = SuggestedStrengthPreviewState(plan: plan)
                suggestedWorkoutPlan = plan
            }
        case .cardio(let type, let indoor):
            if indoor || !type.usesGPS { return { startHomeRecommendation(recommendation) } }
            return {
                launchSuggestedCardio(CardioSuggestion(
                    type: type, durationMinutes: recommendation.durationMinutes ?? 20, intensity: .moderate,
                    indoor: false, rationale: recommendation.reason,
                    citationIDs: [CitationRegistry.piercy2018PhysicalActivityGuidelines.id]))
            }
        case .yoga, .goalAchieved, .browse:
            return nil
        }
    }

    func suggestedStrengthHooks(for plan: EditablePlan) -> SuggestedStrengthEditorHooks {
        SuggestedStrengthEditorHooks(
            isRegenerating: suggestedStrengthPreview.isRegenerating,
            message: suggestedStrengthPreview.unavailableMessage,
            onStart: { edited in
                suggestedStrengthPreview.editedPlan = edited
                handleSuggestedStrength(.start)
            },
            onSuggestAnother: { edited in
                suggestedStrengthPreview.editedPlan = edited
                handleSuggestedStrength(.suggestAnother)
            },
            onCancel: { handleSuggestedStrength(.cancel) })
    }

    func handleSuggestedStrength(_ action: SuggestedStrengthAction) {
        let effect = suggestedStrengthPreview.reduce(action)
        perform(suggestedStrengthEffect: effect)
    }

    private func perform(suggestedStrengthEffect effect: SuggestedStrengthEffect) {
        switch effect {
        case .none:
            break
        case .dismissThenStart(let plan):
            suggestedWorkoutPlan = nil
            Task { @MainActor in
                await Task.yield()
                handleEditorStart(plan)
            }
        case .cancelPresentation:
            suggestedStrengthAlternativeTask?.cancel()
            suggestedStrengthAlternativeTask = nil
            suggestedWorkoutPlan = nil
        case .requestAlternative(let keys, let token):
            requestStrengthAlternative(excluding: keys, token: token)
        }
    }

    private func requestStrengthAlternative(excluding keys: Set<String>, token: UUID) {
        suggestedStrengthAlternativeTask?.cancel()
        let known = suggestedStrengthRequest
        suggestedStrengthAlternativeTask = Task { @MainActor in
            var base = known
            if base == nil {
                base = await loadTodaySuggestionLaunchSnapshot()?.request
            }
            guard !Task.isCancelled else { return }
            guard let base else {
                _ = suggestedStrengthPreview.reduce(.replacementUnavailable(token: token))
                return
            }
            let request = SuggestedStrengthAlternative.request(from: base, excludingKeys: keys)
            let snapshot = CoachSuggestionSnapshotBuilder.make(
                request: request, generatedAt: request.input.engineContext?.asOf ?? Date())
            let option = await Task.detached(priority: .userInitiated) {
                CoachSuggestionService.generate(from: snapshot)
            }.value
            guard !Task.isCancelled else { return }
            suggestedStrengthAlternativeTask = nil
            if let option {
                let plan = SuggestedWorkoutPresenter.editablePlan(
                    for: option, unit: request.unit,
                    warmupMinutes: request.warmupMinutes, cooldownMinutes: request.cooldownMinutes)
                let before = suggestedStrengthPreview.plan
                _ = suggestedStrengthPreview.reduce(.replacementSucceeded(plan, token: token))
                if suggestedStrengthPreview.plan == plan, before != plan {
                    suggestedStrengthRequest = request
                    suggestedWorkoutPlan = plan
                }
            } else {
                _ = suggestedStrengthPreview.reduce(.replacementUnavailable(token: token))
            }
        }
    }
}
