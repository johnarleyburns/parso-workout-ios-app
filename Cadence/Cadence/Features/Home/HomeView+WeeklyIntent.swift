import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    /// The redesigned weekly rings + muscle-balance projection. Pure mapping
    /// over the already-prepared dashboard values and existing ring presenter.
    var redesignedWeekDisplay: RedesignWeekDisplay {
        RedesignWeekPresenter.make(
            strength: dashboard.strength,
            cardio: dashboard.cardio,
            yoga: dashboard.yoga,
            rows: dashboard.volume,
            setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal)
    }

    /// Cheap, date-bounded recompute of just the weekly rings, independent of
    /// `refreshHomeActivitySnapshot`'s full-history projection. Must never call
    /// `WorkoutRepository.allSessions` or `.allCardio`.
    @discardableResult
    func refreshWeeklyIntentSnapshot() async -> Bool {
        guard let container = cadenceModelContainer else { return false }
        let now = Date()
        let weekStart = WeeklyStats.weekStart(now: now)
        let passiveSamples = self.passiveSamples
        let userAge = settings.userAge
        let maximumHROverride = settings.cardioMaximumHROverride
        let snapshot = await Task.detached(priority: .userInitiated) { [container, now, weekStart, passiveSamples, userAge, maximumHROverride] in
            let backgroundContext = ModelContext(container)
            let sessions = (try? WorkoutRepository.sessions(since: weekStart, in: backgroundContext)) ?? []
            let cardio = (try? WorkoutRepository.cardio(since: weekStart, in: backgroundContext)) ?? []
            let mindfulness = (try? backgroundContext.fetch(FetchDescriptor<MindfulnessSession>(
                predicate: #Predicate { $0.start >= weekStart && $0.start <= now }))) ?? []
            let profile = CardioIntensityProfile.forHome(
                passiveSamples: passiveSamples, userAge: userAge, maximumHROverride: maximumHROverride)
            return HomeWeeklyIntentProjection.make(
                sessions: sessions, cardio: cardio, mindfulness: mindfulness,
                weekStart: weekStart, now: now, cardioProfile: profile)
        }.value
        guard !Task.isCancelled else { return false }
        guard weeklyIntent != snapshot else { return false }
        weeklyIntent = snapshot
        await HomeWeeklyIntentCache.store.save(snapshot)
        return true
    }
}
