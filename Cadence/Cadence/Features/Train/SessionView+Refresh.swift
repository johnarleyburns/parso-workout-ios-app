import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension SessionView {
    func refreshSession() async {
        let signature = refreshSignature
        let sessionID = session.id
        let container = context.container
        let prRule = settings.prRule
        let formula = settings.formula
        let plannedNames = SessionViewModel.plannedOnlyNames(session: session)
        let excludedNames = Set(session.exercisesInOrder.map(\.name) + session.plannedExerciseNames)
        let recentCutoff = Calendar.current.date(byAdding: .day, value: -14, to: Date())
            ?? Date().addingTimeInterval(-14 * 86_400)
        let unit = settings.unit
        let buildRender = cache.needsRefresh(signature: signature)

        // The render model build and both recent-history walks are
        // relationship-heavy. Run them on a read-only background
        // ModelContext; the main actor only applies the Sendable result.
        let background = await Task.detached(priority: .userInitiated) {
            let bg = ModelContext(container)
            guard let bgSession = (try? bg.fetch(FetchDescriptor<WorkoutSession>(
                predicate: #Predicate { $0.id == sessionID })))?.first else {
                return (nil as SessionRenderModel.State?, [String: [[Int]]](), [String](), [String: String]())
            }
            let people = (try? bg.fetch(FetchDescriptor<Person>(
                sortBy: [SortDescriptor(\.name)]))) ?? []
            let recent = (try? WorkoutRepository.recentSessions(bg, limit: 21)) ?? []
            let general = SessionRenderModel.generalRepLadders(recentSessions: recent,
                                                               excluding: bgSession)
            // Planned-only movements need a full card (plan, last time, and the
            // workout's pending rep-scheme rows) before their first set exists.
            // Resolve just those names with one bounded predicate, never the
            // entire ~900-row catalog on every structural refresh.
            let plannedExercises = (try? WorkoutRepository.exercises(
                named: bgSession.plannedExerciseNames, in: bg)) ?? []
            let state = buildRender
                ? SessionRenderModel.build(session: bgSession, prRule: prRule,
                                           formula: formula, allPeople: people,
                                           recentSessions: recent,
                                           plannedExercises: plannedExercises)
                : nil
            let sessions14 = (try? WorkoutRepository.sessions(since: recentCutoff,
                                                               in: bg)) ?? []
            let names = SessionViewModel.recentExerciseNames(
                recentSessions: sessions14,
                excludingID: sessionID,
                excludingNames: excludedNames,
                limit: 100)
            let plannedLastTime = SessionViewModel.plannedLastTimeTexts(
                names: plannedNames,
                recentSessions: sessions14,
                excludingID: sessionID,
                unit: unit)
            return (state, general, names, plannedLastTime)
        }.value

        // `.task(id:)` cancels the previous refresh when structure changes.
        // The detached read cannot observe that cancellation, so discard its
        // sentinel value unless this task and the current signature still own
        // the application step.
        guard !Task.isCancelled, signature == refreshSignature else { return }
        if let state = background.0 {
            cache.apply(signature: signature, state: state)
        }
        if generalRepLadders != background.1 { generalRepLadders = background.1 }
        if recentExerciseNames != background.2 { recentExerciseNames = background.2 }
        if plannedLastTimeTexts != background.3 { plannedLastTimeTexts = background.3 }
        let nextPlannedIndex = indexedPlannedExercises()
        if nextPlannedIndex.count != plannedExerciseIndex.count
            || nextPlannedIndex.contains(where: { plannedExerciseIndex[$0.key]?.id != $0.value.id }) {
            plannedExerciseIndex = nextPlannedIndex
        }
        preloadCurrentAndNextExerciseMedia()
        refreshLiveVolume()
        updateLiveActivityNextSet()
        if !appliedInitialExpansion {
            appliedInitialExpansion = true
            if let initiallyExpandedExerciseID {
                inspectedExerciseID = initiallyExpandedExerciseID
            }
        }
        if focusActivePending {
            focusActivePending = false
            inspectedExerciseID = nil
            pendingScrollExerciseID = activeExerciseID ?? pendingScrollExerciseID
        }
        if let target = pendingScrollExerciseID,
           cache.state.contexts.contains(where: { $0.exerciseID == target }) {
            pendingScrollExerciseID = nil
            scrollTarget = target
        }
    }

}
