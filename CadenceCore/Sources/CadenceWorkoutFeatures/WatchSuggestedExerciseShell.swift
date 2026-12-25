import CadenceFeatures
import Foundation
import Observation
import CadenceCore

/// Logic behind the Watch "Suggest exercise" shell. Reads the persisted phone
/// context (no phone reachability needed), assembles the active workout's
/// allocation and asks the session to calculate. Never adds an exercise.
@MainActor @Observable
public final class WatchSuggestedExerciseShell {
    public enum Phase: Equatable {
        case calculating
        /// No usable phone context, or a transient failure; retryable.
        case unavailable
        case noEligibleResult
        case ready(SuggestedWorkoutExercise)
    }

    public static var calculatingTitle: String { featureText("Finding an exercise…") }
    public static var unavailableMessage: String { featureText("Suggestions are updating—sync with iPhone and try again") }
    public static var noResultMessage: String { featureText("No suitable exercise found for this workout") }

    public let session: WatchSingleExerciseSuggestionSession
    private let loadMirror: () -> WatchMesocycleMirror?
    /// Legacy test seam: production loads the 12-week mirror instead.
    private let loadContext: (() -> WatchSingleExerciseSuggestionContext?)?
    private var contextMissing = false
    private var started = false
    /// Names already in the workout at the last start/retry/suggestAnother call.
    /// The generator excludes them, and this guard makes the presentation side
    /// equally strict so a stale generator result can never be shown twice.
    private var activeNames: [String] = []

    public init(session: WatchSingleExerciseSuggestionSession = WatchSingleExerciseSuggestionSession(),
                loadMirror: @escaping () -> WatchMesocycleMirror? = {
                    WatchMesocycleMirrorStore().load()?.mirror
                },
                loadContext: (() -> WatchSingleExerciseSuggestionContext?)? = nil) {
        self.session = session
        self.loadMirror = loadMirror
        self.loadContext = loadContext
    }

    public var phase: Phase {
        if contextMissing { return .unavailable }
        switch session.state {
        case .idle, .calculating: return .calculating
        case .failed: return .unavailable
        case .empty: return .noEligibleResult
        case .ready(let exercise):
            return WatchExerciseSuggestionGuard.isAlreadyInWorkout(exercise.name, activeNames: activeNames)
                ? .noEligibleResult
                : .ready(exercise)
        }
    }

    /// Starts once per presentation; Retry calls `retry`.
    public func start(activeNames: [String], activeWorkingSets: [WatchSuggestionSet]) {
        guard !started else { return }
        started = true
        self.activeNames = activeNames
        calculate(activeNames: activeNames, activeWorkingSets: activeWorkingSets)
    }

    public func retry(activeNames: [String], activeWorkingSets: [WatchSuggestionSet]) {
        self.activeNames = activeNames
        calculate(activeNames: activeNames, activeWorkingSets: activeWorkingSets)
    }

    /// Excludes the shown candidate and visibly returns to `.calculating`.
    public func suggestAnother(activeNames: [String], activeWorkingSets: [WatchSuggestionSet]) {
        self.activeNames = activeNames
        guard let input = makeInput(activeNames: activeNames, activeWorkingSets: activeWorkingSets) else {
            contextMissing = true
            session.cancel()
            return
        }
        contextMissing = false
        session.suggestAnother(input: input)
    }

    public func cancel() {
        session.cancel()
        started = false
    }

    private func calculate(activeNames: [String], activeWorkingSets: [WatchSuggestionSet]) {
        guard let input = makeInput(activeNames: activeNames, activeWorkingSets: activeWorkingSets) else {
            contextMissing = true
            session.cancel()
            return
        }
        contextMissing = false
        session.suggest(input: input)
    }

    private func makeInput(activeNames: [String],
                           activeWorkingSets: [WatchSuggestionSet]) -> SuggestedWorkoutInput? {
        if let loadContext {
            guard let context = loadContext() else { return nil }
            return WatchSingleExerciseSuggestionAssembler.make(
                context: context,
                activeExerciseNames: activeNames,
                activeWorkingSets: activeWorkingSets,
                transientExcludedCandidateIDs: [])
        }
        guard let mirror = loadMirror() else { return nil }
        return WatchMesocycleInputBuilder.strengthInput(
            from: mirror,
            activeExerciseNames: activeNames,
            activeWorkingSets: activeWorkingSets)
    }
}
