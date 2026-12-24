import CadenceFeatures
import Foundation
import CadenceCore

/// Per-render snapshot of everything `SessionView` needs to render exercise
/// cards without scanning SwiftData on every keystroke. An `Equatable Signature`
/// gates rebuilds; identical signatures skip the work.
public enum SessionRenderModel {

    /// Compact, collapsed-card copy. It intentionally contains no editing
    /// affordances; the disclosure control is the only collapsed interaction.
    ///
    /// With partners the combined `6/6 sets` line is dropped in favour of one
    /// per-performer prior-session segment (`Me: …; Sam: …`, owner first, roster
    /// order); a performer with no prior sets contributes nothing, and when
    /// nobody has history the counts summary returns so the card is never blank
    /// (field test 2026-08-20 issue 2, decision D5).
    public static func compactSummary(context: ExerciseContext,
                                      unit: MeasurementUnitPreference) -> String {
        if context.hasPlannedWork, context.pendingSets.isEmpty,
           let done = completedSummary(context: context, unit: unit) {
            return done
        }
        guard context.hasPartners else {
            return countsSummary(context: context, unit: unit)
        }
        let segments = context.performerContexts.compactMap {
            lastTimeSegment(label: $0.label, sets: $0.lastTimeSets, unit: unit)
        }
        guard !segments.isEmpty else {
            return countsSummary(context: context, unit: unit)
        }
        return segments.joined(separator: "; ")
    }

    /// The current workout's completed work, used once an exercise has no
    /// outstanding planned rows. This must outrank the prior-session context;
    /// otherwise a completed card keeps showing the same "Last time" text that
    /// was visible when the workout began.
    public static func completedSummary(context: ExerciseContext,
                                        unit: MeasurementUnitPreference) -> String? {
        let working = context.sets.filter { !$0.isWarmup }
        guard !working.isEmpty else { return nil }
        let segments = context.performerContexts.compactMap { performer -> String? in
            let sets = working.filter { set in
                performer.isMe ? set.isOwnerSet : set.performedBy?.personID == performer.performerID
            }
            guard !sets.isEmpty else { return nil }
            return "\(performer.label): " + sets.map { setLineText($0, unit: unit) }.joined(separator: ", ")
        }
        return segments.isEmpty ? nil : {
            #if os(Linux)
            "Done: "
            #else
            String(localized: "Done: ", bundle: FeatureLocalization.bundle)
            #endif
        }() + segments.joined(separator: "; ")
    }

    /// The combined `6/6 sets · reps · weight · BW` summary, used solo and as
    /// the fallback when no partner performer has prior-session history.
    private static func countsSummary(context: ExerciseContext,
                                      unit: MeasurementUnitPreference) -> String {
        let completed = context.sets.filter { !$0.isWarmup }.count
        let planned = completed + context.pendingSets.count
        var parts = [{
            #if os(Linux)
            "\(completed)/\(max(completed, planned)) sets"
            #else
            String(localized: "\(completed)/\(max(completed, planned)) sets", bundle: FeatureLocalization.bundle)
            #endif
        }()]
        let reps = (context.sets.filter { !$0.isWarmup }.map(\.reps) + context.pendingSets.map(\.targetReps)).filter { $0 > 0 }
        if let minReps = reps.min(), let maxReps = reps.max() {
            parts.append(minReps == maxReps ? {
                #if os(Linux)
                "\(minReps) reps"
                #else
                String(localized: "\(minReps) reps", bundle: FeatureLocalization.bundle)
                #endif
            }() : {
                #if os(Linux)
                "\(minReps)–\(maxReps) reps"
                #else
                String(localized: "\(minReps)–\(maxReps) reps", bundle: FeatureLocalization.bundle)
                #endif
            }())
        }
        let weights = context.sets.filter { !$0.isWarmup && !$0.usesBodyweight }.map(\.weight) +
            context.pendingSets.compactMap(\.targetWeightKg)
        if !weights.isEmpty, let minWeight = weights.min(), let maxWeight = weights.max() {
            let low = Format.weight(minWeight, unit: unit)
            let high = Format.weight(maxWeight, unit: unit)
            parts.append(low == high ? low : "\(low)–\(high)")
        } else if context.sets.contains(where: { !$0.isWarmup && $0.usesBodyweight }) {
            parts.append("BW")
        }
        let partners = context.performerContexts.filter { !$0.isMe }.map(\.label)
        if !partners.isEmpty { parts.append(partners.joined(separator: ", ")) }
        return parts.joined(separator: " · ")
    }

    /// The one-line caption drawn under a collapsed exercise name. Solo work
    /// gets sets done plus the last load; partner work falls back to the
    /// per-performer history line so the caption never implies combined sets.
    public static func collapsedLine(context: ExerciseContext,
                                     unit: MeasurementUnitPreference) -> String {
        let completed = context.sets.filter { !$0.isWarmup }.count
        let planned = max(completed, completed + context.pendingSets.count)
        var parts: [String] = [{
            #if os(Linux)
            "\(completed)/\(planned) sets"
            #else
            String(localized: "\(completed)/\(planned) sets", bundle: FeatureLocalization.bundle)
            #endif
        }()]
        if context.hasPartners, !context.performerContexts.isEmpty {
            return compactSummary(context: context, unit: unit)
        }
        let lastPrefix: String = {
            #if os(Linux)
            "Last: "
            #else
            String(localized: "Last: ", bundle: FeatureLocalization.bundle)
            #endif
        }()
        if let last = context.sets.last(where: { !$0.isWarmup }) {
            parts.append(lastPrefix + setLineText(last, unit: unit))
        } else if let prior = context.performerContexts.first?.lastTimeSets.last {
            parts.append(lastPrefix + setLineText(prior, unit: unit))
        } else if let pending = context.pendingSets.first {
            parts.append({
                #if os(Linux)
                "Target \(pending.targetReps) reps"
                #else
                String(localized: "Target \(pending.targetReps) reps", bundle: FeatureLocalization.bundle)
                #endif
            }())
        }
        return parts.joined(separator: " · ")
    }

    /// One performer's collapsed "last time" segment, e.g. `Me: 185 lb × 5, 190 lb × 6`.
    /// `nil` when the performer has no prior-session sets — never a fake 0.
    public static func lastTimeSegment(label: String, sets: [SetDisplay],
                                       unit: MeasurementUnitPreference) -> String? {
        guard !sets.isEmpty else { return nil }
        return "\(label): " + sets.map { setLineText($0, unit: unit) }.joined(separator: ", ")
    }

    /// One prior set as text, shared by the collapsed and expanded cards and the
    /// set editor: `180 lb × 8`, `BW × 12`, `BW + 10 kg × 12`.
    public static func setLineText(_ set: SetDisplay, unit: MeasurementUnitPreference) -> String {
        if set.usesBodyweight {
            let added = set.weight > 0 ? " + \(Format.weightValue(set.weight, unit: unit)) \(unit.abbreviation)" : ""
            return "BW\(added) × \(set.reps)"
        }
        return "\(Format.weightValue(set.weight, unit: unit)) \(unit.abbreviation) × \(set.reps)"
    }

    /// A single set as displayed in a completed set row.
    public struct SetDisplay: Equatable, Identifiable, Sendable {
        public var id: UUID { setID }
        public var setID: UUID
        public var weight: Double
        public var reps: Int
        public var rpe: Double?
        public var isWarmup: Bool
        public var kind: SetKind
        public var usesBodyweight: Bool
        public var isOwnerSet: Bool
        public var performedBy: PerformerRef?
        public var isAllTimePR: Bool

        public init(setID: UUID, weight: Double, reps: Int, rpe: Double?, isWarmup: Bool,
                    kind: SetKind = .working, usesBodyweight: Bool, isOwnerSet: Bool,
                    performedBy: PerformerRef?, isAllTimePR: Bool) {
            self.setID = setID
            self.weight = weight
            self.reps = reps
            self.rpe = rpe
            self.isWarmup = isWarmup
            self.kind = kind
            self.usesBodyweight = usesBodyweight
            self.isOwnerSet = isOwnerSet
            self.performedBy = performedBy
            self.isAllTimePR = isAllTimePR
        }
    }

    public struct PerformerRef: Equatable, Sendable {
        public var personID: UUID
        public var isMe: Bool
        public var name: String

        public init(personID: UUID, isMe: Bool, name: String) {
            self.personID = personID
            self.isMe = isMe
            self.name = name
        }
    }

    /// Pre-computed context for one exercise card, scoped to one performer.
    public struct PerformerContext: Equatable, Sendable {
        public var performerID: UUID?
        public var label: String
        public var isMe: Bool
        public var lastTimeSets: [SetDisplay] = []
        public var pr: Double?
        public var prRuleName: String = ""
        public var priorSamples: [SetSample] = []
        public var firstWorkingWeightKg: Double?
        public var repLadders: [[Int]] = []
        /// This performer's working-set rep ladders across ALL movements, oldest
        /// first — how they train in general when they have never done THIS lift
        /// (field test 2026-08-19 #3).
        public var generalRepLadders: [[Int]] = []
        /// Literal last non-warmup set of the most recent prior session.
        public var lastPriorWorkingSet: SetSample?

        public init(performerID: UUID?, label: String, isMe: Bool,
                    lastTimeSets: [SetDisplay], pr: Double?, prRuleName: String,
                    priorSamples: [SetSample], firstWorkingWeightKg: Double?,
                    repLadders: [[Int]], generalRepLadders: [[Int]] = [],
                    lastPriorWorkingSet: SetSample? = nil) {
            self.performerID = performerID
            self.label = label
            self.isMe = isMe
            self.lastTimeSets = lastTimeSets
            self.pr = pr
            self.prRuleName = prRuleName
            self.priorSamples = priorSamples
            self.firstWorkingWeightKg = firstWorkingWeightKg
            self.repLadders = repLadders
            self.generalRepLadders = generalRepLadders
            self.lastPriorWorkingSet = lastPriorWorkingSet
        }
    }

    public struct PendingSetDisplay: Equatable, Identifiable, Sendable {
        public var id: String { "\(performerID?.uuidString ?? "owner")-\(setIndex)" }
        public var performerID: UUID?
        public var performerName: String
        public var setIndex: Int
        public var targetReps: Int
        public var targetWeightKg: Double?
        public var kind: SetKind

        public init(performerID: UUID?, performerName: String, setIndex: Int,
                    targetReps: Int, targetWeightKg: Double?, kind: SetKind = .working) {
            self.performerID = performerID
            self.performerName = performerName
            self.setIndex = setIndex
            self.targetReps = targetReps
            self.targetWeightKg = targetWeightKg
            self.kind = kind
        }
    }

    /// Everything needed to render one exercise card.
    public struct ExerciseContext: Equatable, Sendable {
        public var exerciseID: UUID
        public var name: String
        public var sets: [SetDisplay] = []
        public var pendingCount: Int = 0
        public var pendingReps: [Int] = []
        public var pendingSets: [PendingSetDisplay] = []
        public var performerContexts: [PerformerContext] = []
        public var hasPlannedWork: Bool = false
        public var hasPartners: Bool { performerContexts.count > 1 }
        /// The performer whose pending row leads the card — the alternation
        /// answer for "who goes next" on this exercise. `nil` is the owner; with
        /// no pending rows the field is `nil` and callers fall back to rotation.
        public var nextPerformerID: UUID? { pendingSets.first?.performerID }

        /// The first row in the interleaved pending list is the actionable row.
        /// A partner's set index is local to that performer, so comparing it to
        /// the exercise-wide completed count can hide the quick-log affordance.
        public func isCurrentPending(_ pending: PendingSetDisplay) -> Bool {
            if let first = pendingSets.first {
                return first.id == pending.id
            }
            return pending.setIndex == sets.filter { !$0.isWarmup }.count
        }

        /// The working-set number shown to the lifter. `PendingSetDisplay.setIndex`
        /// is the combined plan index (warm-ups included); this counts only the
        /// working rows for this performer so a warm-up does not make the first
        /// working set read "set 2".
        public func workingSetNumber(for pending: PendingSetDisplay) -> Int {
            guard pending.kind != .warmup else { return pending.setIndex + 1 }
            if pendingSets.isEmpty, !pendingReps.isEmpty {
                return pending.setIndex + 1
            }
            let performerID = pending.performerID
            let completed = sets.filter {
                !$0.isWarmup && (performerID == nil
                    ? $0.isOwnerSet
                    : $0.performedBy?.personID == performerID)
            }.count
            let priorPending = pendingSets.prefix { $0.id != pending.id }
                .filter { $0.performerID == performerID && $0.kind != .warmup }
                .count
            return completed + priorPending + 1
        }

        public init(exerciseID: UUID, name: String, sets: [SetDisplay],
                    pendingCount: Int, pendingReps: [Int],
                    performerContexts: [PerformerContext],
                    pendingSets: [PendingSetDisplay] = [],
                    hasPlannedWork: Bool = false) {
            self.exerciseID = exerciseID
            self.name = name
            self.sets = sets
            self.pendingCount = pendingCount
            self.pendingReps = pendingReps
            self.performerContexts = performerContexts
            self.pendingSets = pendingSets
            self.hasPlannedWork = hasPlannedWork
        }
    }

    /// The full precomputed render state.
    public struct State: Sendable {
        public var contexts: [ExerciseContext]
        public var prSetIDs: Set<UUID>

        public init(contexts: [ExerciseContext], prSetIDs: Set<UUID>) {
            self.contexts = contexts
            self.prSetIDs = prSetIDs
        }

        /// Check whether a candidate set would be a PR for the owner against
        /// cached prior samples — no SwiftData scan.
        public func wouldBePR(weightKg: Double, reps: Int, isWarmup: Bool,
                              rule: PRRule, formula: OneRepMaxFormula,
                              for exerciseID: UUID) -> Bool {
            guard let ctx = contexts.first(where: { $0.exerciseID == exerciseID }),
                  let owner = ctx.performerContexts.first(where: { $0.isMe }) else {
                return false
            }
            let candidate = SetSample(weight: weightKg, reps: reps, isWarmup: isWarmup)
            return PRCalculator.isNewPR(candidate: candidate, previous: owner.priorSamples,
                                        rule: rule, formula: formula)
        }

        /// The next outstanding set for one performer on one exercise. The set
        /// editor uses it so switching "Who did this set?" re-targets the reps and
        /// weight to that person (field test 2026-08-19 #2).
        public func nextPendingSet(forExerciseID id: UUID,
                                   performerID: UUID?) -> PendingSetDisplay? {
            contexts.first { $0.exerciseID == id }?
                .pendingSets.first { $0.performerID == performerID }
        }

        /// One performer's precomputed history for an exercise, ready for
        /// `PerformerSetPlanner` — no SwiftData scan on the editor's hot path.
        public func performerHistory(forExerciseID id: UUID,
                                     performerID: UUID?) -> PerformerSetPlanner.History {
            guard let performer = contexts.first(where: { $0.exerciseID == id })?
                .performerContexts.first(where: { $0.performerID == performerID })
            else { return .empty }
            return PerformerSetPlanner.History(
                repLadders: performer.repLadders,
                generalRepLadders: performer.generalRepLadders,
                firstWorkingWeightKg: performer.firstWorkingWeightKg,
                weightSamples: performer.priorSamples,
                lastPriorWorkingSet: performer.lastPriorWorkingSet)
        }
    }

    /// Cache-invalidation key. Keystroke state (weight/reps/RPE fields) is
    /// structurally absent — only structural session changes drive a rebuild.
    public struct Signature: Equatable {
        public var sessionID: UUID
        public var setCount: Int
        public var latestSetUpdate: Date?
        public var exerciseIDs: [UUID]
        public var plannedNames: [String]
        public var plannedRepLadder: [Int]
        public var rosterIDs: [String]
        public var prRule: PRRule
        public var formula: OneRepMaxFormula

        public init(sessionID: UUID, setCount: Int, latestSetUpdate: Date?,
                    exerciseIDs: [UUID], plannedNames: [String],
                    plannedRepLadder: [Int] = [],
                    rosterIDs: [String], prRule: PRRule, formula: OneRepMaxFormula) {
            self.sessionID = sessionID
            self.setCount = setCount
            self.latestSetUpdate = latestSetUpdate
            self.exerciseIDs = exerciseIDs
            self.plannedNames = plannedNames
            self.plannedRepLadder = plannedRepLadder
            self.rosterIDs = rosterIDs
            self.prRule = prRule
            self.formula = formula
        }
    }

    /// Compute the signature from a session + settings. Keystroke state is not
    /// an input — keystrokes never produce a new signature.
    public static func signature(session: WorkoutSession,
                                 prRule: PRRule,
                                 formula: OneRepMaxFormula) -> Signature {
        let sets = session.orderedSets
        let latest = sets.map(\.updatedAt).max()
        let exerciseIDs = WorkoutSession.distinctExercises(inOrder: sets).map(\.id)
        return Signature(
            sessionID: session.id,
            setCount: sets.count,
            latestSetUpdate: latest,
            exerciseIDs: exerciseIDs,
            plannedNames: session.plannedExerciseNames,
            plannedRepLadder: session.plannedRepLadder,
            rosterIDs: session.activePartnerIDs,
            prRule: prRule,
            formula: formula
        )
    }

    /// Build the full render state. Pure — no side effects.
    ///
    /// `recentSessions` is the user's recent training history (any order); it is
    /// used ONLY to derive each performer's habitual rep pattern across movements
    /// they have trained, so a partner who has never done *this* lift still gets
    /// their own usual reps instead of the generic 5 (field test 2026-08-19 #3).
    /// Passing an empty array reproduces the previous behaviour exactly.
    public static func build(session: WorkoutSession,
                             prRule: PRRule,
                             formula: OneRepMaxFormula,
                             allPeople: [Person],
                             recentSessions: [WorkoutSession] = [],
                             plannedExercises: [Exercise] = []) -> State {
        var contexts: [ExerciseContext] = []
        var prSetIDs = Set<UUID>()

        let hasPartners = SessionRoster.hasPartners(activePartnerIDs: session.activePartnerIDs, allPeople: allPeople)
        let activePartners = SessionRoster.scopedPartners(activePartnerIDs: session.activePartnerIDs, allPeople: allPeople)
        let generalLadders = generalRepLadders(recentSessions: recentSessions, excluding: session)

        let loggedExercises = session.exercisesInOrder
        let loggedIDs = Set(loggedExercises.map(\.id))
        // Never trap on persisted data: a repeated name keeps its first position.
        let plannedOrder = Dictionary(session.plannedExerciseNames.enumerated().map {
            ($0.element.lowercased(), $0.offset)
        }, uniquingKeysWith: { first, _ in first })
        let planned = plannedExercises.filter { exercise in
            guard !loggedIDs.contains(exercise.id) else { return false }
            return session.plannedExerciseNames.contains {
                $0.caseInsensitiveCompare(exercise.name) == .orderedSame
            }
        }.sorted { lhs, rhs in
            let left = plannedOrder[lhs.name.lowercased()] ?? Int.max
            let right = plannedOrder[rhs.name.lowercased()] ?? Int.max
            if left != right { return left < right }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }

        for exercise in loggedExercises + planned {
            let exerciseSets = session.orderedSets.filter { $0.exercise?.id == exercise.id }
            let allExerciseSets = (exercise.sets ?? [])
            let excludingCurrent = allExerciseSets.filter { $0.session?.id != session.id }

            // Build completed set displays + detect all-time PRs
            var displayedSets: [SetDisplay] = []
            let ownerSamples = exerciseSets.filter(\.isOwnerSet).map { SetSample.from($0) }
            let ownerHistory = excludingCurrent.filter(\.isOwnerSet).map { SetSample.from($0) }
            let progressivePRs = PRCalculator.progressivePRIndices(ownerSamples, prior: ownerHistory,
                                                                    rule: prRule, formula: formula)
            var ownerSampleIndex = 0
            for set in exerciseSets {
                let isPR = set.isOwnerSet && progressivePRs.contains(ownerSampleIndex)
                if set.isOwnerSet { ownerSampleIndex += 1 }
                if isPR { prSetIDs.insert(set.id) }

                displayedSets.append(SetDisplay(
                    setID: set.id,
                    weight: set.weight,
                    reps: set.reps,
                    rpe: set.rpe,
                    isWarmup: set.isWarmup,
                    kind: set.kind,
                    usesBodyweight: set.usesBodyweight,
                    isOwnerSet: set.isOwnerSet,
                    performedBy: performerRef(set.performedBy),
                    isAllTimePR: isPR
                ))
            }

            // Build performer contexts
            var performerContexts: [PerformerContext] = []

            performerContexts.append(performerContext(
                performerID: nil, label: "Me", isMe: true,
                exercise: exercise, excluding: session, prRule: prRule, formula: formula,
                generalRepLadders: generalLadders[performerKey(nil)] ?? []))

            if hasPartners {
                for partner in activePartners {
                    // An explicitly added partner is part of set planning even
                    // before they have history for this movement. Their editor
                    // can then resolve a general rep pattern (or its fallback)
                    // independently from the owner's coach ladder.
                    performerContexts.append(performerContext(
                        performerID: partner.id, label: partner.name, isMe: false,
                        exercise: exercise, excluding: session, prRule: prRule, formula: formula,
                        generalRepLadders: generalLadders[performerKey(partner.id)] ?? []))
                }
            }

            let ownerPlan = plannedSets(forPerformerID: nil, exerciseName: exercise.name, session: session)
            // The legacy session ladder sizes pending rows but is not an explicit
            // plan for this movement, so it must not outrank the performer's history.
            let explicitOwnerPlan = session.explicitPlannedSets(forPerformerID: nil,
                                                                exerciseName: exercise.name)
            let configuredOrder = SessionRoster.roster(
                activePartnerIDs: session.activePartnerIDs, allPeople: allPeople)
                .map { $0.isMe ? nil : $0.id }
            let fallbackOrder = performerContexts.map(\.performerID)
            let order = configuredOrder + fallbackOrder.filter { !configuredOrder.contains($0) }
            let partnerHasOwnPlan = performerContexts.contains { performer in
                !performer.isMe && session.explicitPlannedSets(
                    forPerformerID: performer.performerID,
                    exerciseName: exercise.name) != nil
            }

            let pendingSets: [PendingSetDisplay]
            if hasPartners, !partnerHasOwnPlan, !ownerPlan.isEmpty, !order.isEmpty {
                // A routine's planned set count is the shared total for the
                // round, not one copy per lifter. Partners alternate the same
                // remaining planned rows so five planned sets read as five,
                // never ten (field report 2026-12-23).
                var workingSeen = 0
                var warmupSeen = 0
                var remainingIndices: [Int] = []
                for (index, prescription) in ownerPlan.enumerated() {
                    let isWarm = prescription.isWarmup || prescription.kind == .warmup
                    let seen = isWarm ? warmupSeen : workingSeen
                    let completed = isWarm
                        ? exerciseSets.filter(\.isWarmup).count
                        : exerciseSets.filter { !$0.isWarmup }.count
                    if seen >= completed { remainingIndices.append(index) }
                    if isWarm { warmupSeen += 1 } else { workingSeen += 1 }
                }
                let lastWorking = exerciseSets
                    .filter { !$0.isWarmup }
                    .sorted { $0.order < $1.order }
                    .last
                let lastPerformer: UUID? = lastWorking.flatMap { set -> UUID? in
                    set.isOwnerSet ? nil : set.performedBy?.id
                }
                var cursor: Int
                if let lastPerformer, let lastIndex = order.firstIndex(of: lastPerformer) {
                    cursor = (lastIndex + 1) % order.count
                } else {
                    cursor = 0
                }
                var rows: [PendingSetDisplay] = []
                for index in remainingIndices {
                    let performerID = order[cursor % order.count]
                    cursor += 1
                    let performer = performerContexts.first { $0.performerID == performerID }
                        ?? performerContexts[0]
                    let performerSets = exerciseSets
                        .filter { setPerformedBy($0, performerID: performer.performerID) && !$0.isWarmup }
                        .sorted { $0.order < $1.order }
                    let history = PerformerSetPlanner.History(
                        repsLoggedThisSession: performerSets.map(\.reps),
                        repLadders: performer.repLadders,
                        generalRepLadders: performer.generalRepLadders,
                        firstWorkingWeightKg: performer.firstWorkingWeightKg,
                        lastWeightThisSessionKg: performerSets.last?.weight,
                        lastPriorWorkingSet: performer.lastPriorWorkingSet)
                    let explicitPlan = session.explicitPlannedSets(
                        forPerformerID: performer.performerID,
                        exerciseName: exercise.name)
                    let workoutPlan = explicitPlan ?? (performer.isMe ? ownerPlan : [])
                    let resolved = PerformerSetPlanner.resolve(
                        setIndex: index,
                        performerPlan: workoutPlan,
                        ownerPlan: explicitOwnerPlan ?? [],
                        ownerLadder: performer.isMe && !session.plannedRepLadder.isEmpty
                            ? session.plannedRepLadder : nil,
                        isOwner: performer.isMe,
                        history: history,
                        formula: formula)
                    let isWarm = resolved.kind == .warmup
                    let targetWeight: Double?
                    if isWarm {
                        if let explicitPlan {
                            targetWeight = explicitPlan.indices.contains(index)
                                ? explicitPlan[index].targetWeightKg : nil
                        } else if performer.isMe {
                            targetWeight = ownerPlan.indices.contains(index)
                                ? ownerPlan[index].targetWeightKg : nil
                        } else {
                            targetWeight = nil
                        }
                    } else {
                        let workingPlan = (explicitPlan ?? (performer.isMe ? ownerPlan : []))
                            .filter { !$0.isWarmup && $0.kind != .warmup }
                        let completedOfKind = workingPlan.isEmpty ? 0 : performerSets.count
                        targetWeight = QuickLogPolicy.preferredWeight(for: .init(
                            plannedTargetsKg: workingPlan.isEmpty
                                ? [] : workingPlan.map(\.targetWeightKg),
                            completedOfKind: completedOfKind,
                            targetReps: resolved.reps,
                            lastWorkingWeightKg: performerSets.last?.weight,
                            resolvedDefaultKg: resolved.weightKg,
                            isWarmup: false))
                    }
                    rows.append(PendingSetDisplay(
                        performerID: performer.performerID, performerName: performer.label,
                        setIndex: index,
                        targetReps: resolved.kind == .warmup ? resolved.reps
                            : (WorkoutEntryPreference.reps(in: session, performerID: performer.performerID) ?? resolved.reps),
                        targetWeightKg: targetWeight, kind: resolved.kind))
                }
                pendingSets = rows
            } else {
                var pendingByPerformer: [(performerID: UUID?, rows: [PendingSetDisplay])] = []
                for performer in performerContexts {
                    // A per-performer plan entered in the editor is that performer's
                    // own target and OUTRANKS their history (field test 2026-08-19
                    // #1). Absent an entry this resolves to the owner's prescription,
                    // exactly as it did before the field existed.
                    let explicitPlan = session.explicitPlannedSets(forPerformerID: performer.performerID,
                                                                   exerciseName: exercise.name)
                    let plan = explicitPlan ?? ownerPlan
                    let performerSets = exerciseSets
                        .filter { setPerformedBy($0, performerID: performer.performerID) && !$0.isWarmup }
                        .sorted { $0.order < $1.order }
                    let loggedWarmups = exerciseSets
                        .filter { setPerformedBy($0, performerID: performer.performerID) && $0.isWarmup }
                        .count
                    let history = PerformerSetPlanner.History(
                        repsLoggedThisSession: performerSets.map(\.reps),
                        repLadders: performer.repLadders,
                        generalRepLadders: performer.generalRepLadders,
                        firstWorkingWeightKg: performer.firstWorkingWeightKg,
                        lastWeightThisSessionKg: performerSets.last?.weight,
                        lastPriorWorkingSet: performer.lastPriorWorkingSet)
                    var rows: [PendingSetDisplay] = []
                    // Skip already-logged rows per KIND, not by the combined plan
                    // index. A plan with a warm-up + working sets used to re-render
                    // the first working row after the warm-up was logged because
                    // warm-ups are excluded from `performerSets`.
                    var warmupSeen = 0
                    var workingSeen = 0
                    var pendingIndices: [Int] = []
                    for (index, prescription) in plan.enumerated() {
                        let isWarmPlan = prescription.isWarmup || prescription.kind == .warmup
                        let completedOfKind = isWarmPlan ? loggedWarmups : performerSets.count
                        let seen = isWarmPlan ? warmupSeen : workingSeen
                        if seen >= completedOfKind { pendingIndices.append(index) }
                        if isWarmPlan { warmupSeen += 1 } else { workingSeen += 1 }
                    }
                    for index in pendingIndices {
                        // The workout-wide Rep Scheme is a plan: it must outrank
                        // old history for every unstarted movement so the rows the
                        // athlete checks are exactly the scheme they chose.
                        // The owner's workout-wide Rep Scheme outranks history. A
                        // partner without their own plan keeps their own habitual
                        // reps, matching the existing partner-parity behavior.
                        let workoutPlan = explicitPlan
                            ?? (performer.isMe ? ownerPlan : [])
                        let resolved = PerformerSetPlanner.resolve(
                            setIndex: index,
                            performerPlan: workoutPlan,
                            ownerPlan: explicitOwnerPlan ?? [],
                            ownerLadder: performer.isMe && !session.plannedRepLadder.isEmpty
                                ? session.plannedRepLadder : nil,
                            isOwner: performer.isMe,
                            history: history,
                            formula: formula)
                        let isWarm = resolved.kind == .warmup
                        let targetWeight: Double?
                        if isWarm {
                            // A warm-up only uses a load explicitly entered for
                            // this performer. Never let history hand it the
                            // previous working set's load (strength-flow v2 F6).
                            if let explicitPlan {
                                targetWeight = explicitPlan.indices.contains(index)
                                    ? explicitPlan[index].targetWeightKg : nil
                            } else if performer.isMe {
                                targetWeight = ownerPlan.indices.contains(index)
                                    ? ownerPlan[index].targetWeightKg : nil
                            } else {
                                targetWeight = nil
                            }
                        } else {
                            // The displayed row and the one-tap check share the
                            // same precedence: a ramp row keeps its own target,
                            // while a flat plan carries a deliberate change.
                            // Partners only inherit their OWN plan here; absent
                            // one, their history stays authoritative.
                            let workingPlan = (explicitPlan ?? (performer.isMe ? ownerPlan : []))
                                .filter { !$0.isWarmup && $0.kind != .warmup }
                            targetWeight = QuickLogPolicy.preferredWeight(for: .init(
                                plannedTargetsKg: workingPlan.isEmpty
                                    ? [] : workingPlan.map(\.targetWeightKg),
                                completedOfKind: workingPlan.isEmpty ? 0 : performerSets.count,
                                targetReps: resolved.reps,
                                lastWorkingWeightKg: performerSets.last?.weight,
                                resolvedDefaultKg: resolved.weightKg,
                                isWarmup: false))
                        }
                        rows.append(PendingSetDisplay(
                            performerID: performer.performerID, performerName: performer.label,
                            setIndex: index, targetReps: resolved.kind == .warmup ? resolved.reps
                                : (WorkoutEntryPreference.reps(in: session, performerID: performer.performerID) ?? resolved.reps),
                            targetWeightKg: targetWeight, kind: resolved.kind))
                    }
                    pendingByPerformer.append((performer.performerID, rows))
                }
                // Partners train the same movement together, so the remaining work
                // ALTERNATES: my set 1, their set 1, my set 2, … — never two
                // consecutive rows from one performer while the other still owes
                // rows (field test 2026-08-19 #1; decision D2).
                let orderedGroups = pendingByPerformer.sorted { lhs, rhs in
                    let left = order.firstIndex(of: lhs.performerID) ?? order.count
                    let right = order.firstIndex(of: rhs.performerID) ?? order.count
                    return left < right
                }.map(\.rows)
                pendingSets = SetAlternation.spread(orderedGroups)
            }
            let ownerPending = pendingSets.filter { $0.performerID == nil }
            let pendingReps = ownerPending.map(\.targetReps)

            contexts.append(ExerciseContext(
                exerciseID: exercise.id,
                name: exercise.name,
                sets: displayedSets,
                pendingCount: pendingSets.count,
                pendingReps: pendingReps,
                performerContexts: performerContexts,
                pendingSets: pendingSets,
                hasPlannedWork: !ownerPlan.isEmpty
            ))
        }

        return State(contexts: contexts, prSetIDs: prSetIDs)
    }

    // MARK: - Private helpers

    private static func performerContext(performerID: UUID?, label: String, isMe: Bool,
                                          exercise: Exercise, excluding session: WorkoutSession?,
                                          prRule: PRRule, formula: OneRepMaxFormula,
                                          generalRepLadders: [[Int]] = []) -> PerformerContext {
        let last: [SetEntry]
        let pr: Double?
        let samples: [SetSample]
        let firstWeight: Double?
        let ladders: [[Int]]
        let lastWorking: SetSample?

        if isMe {
            lastWorking = WorkoutRepository.lastWorkingSet(for: exercise, performedBy: nil, excluding: session)
            last = WorkoutRepository.lastTimeSets(for: exercise, excluding: session)
            pr = WorkoutRepository.currentPR(for: exercise, rule: prRule, formula: formula, excluding: session)
            samples = (exercise.sets ?? [])
                .filter { $0.isOwnerSet }
                .map { SetSample.from($0) }
            firstWeight = WorkoutRepository.firstWorkingSetWeight(for: exercise, performedBy: nil, excluding: session)
            ladders = WorkoutRepository.repLadderHistory(for: exercise, performedBy: nil, excluding: session)
        } else {
            let person = (exercise.sets ?? []).compactMap(\.performedBy).first { $0.id == performerID }
            lastWorking = person.flatMap { WorkoutRepository.lastWorkingSet(for: exercise, performedBy: $0, excluding: session) }
            // A partner with no sets on this movement has no "last time" — the
            // repository's nil-person query means the owner, so guard on the
            // person actually existing (field test 2026-08-20 issue 2, D5).
            last = person.map { WorkoutRepository.lastTimeSets(for: exercise, performedBy: $0, excluding: session) } ?? []
            // Partner PR not computed — only owner sets count
            pr = nil
            samples = (exercise.sets ?? [])
                .filter { $0.performedBy?.id == performerID }
                .map { SetSample.from($0) }
            firstWeight = WorkoutRepository.firstWorkingSetWeight(for: exercise, performedBy: person, excluding: session)
            ladders = WorkoutRepository.repLadderHistory(for: exercise, performedBy: person, excluding: session)
        }

        return PerformerContext(
            performerID: performerID,
            label: label,
            isMe: isMe,
            lastTimeSets: last.map { setDisplay($0) },
            pr: pr,
            prRuleName: prRule.displayName,
            priorSamples: samples,
            firstWorkingWeightKg: firstWeight,
            repLadders: ladders,
            generalRepLadders: generalRepLadders,
            lastPriorWorkingSet: lastWorking
        )
    }

    /// Stable dictionary key for a performer; the owner is `performedBy == nil`.
    public static func performerKey(_ id: UUID?) -> String { id?.uuidString ?? "owner" }

    /// The prescription stored for one performer, or nil when they have none.
    /// Unlike `WorkoutSession.plannedPrescriptions(forPerformerID:)` this never
    /// substitutes the owner's plan, so callers can tell "planned" from "absent".
    private static func plannedSets(forPerformerID id: UUID?, exerciseName: String,
                                    session: WorkoutSession) -> [PlannedSetPrescription] {
        session.explicitPlannedSets(forPerformerID: id, exerciseName: exerciseName)
            ?? session.plannedRepLadder.map {
                PlannedSetPrescription(targetReps: $0,
                                       targetWeightKg: session.prescribedLoadKg > 0 ? session.prescribedLoadKg : nil)
            }
    }

    /// Each performer's working-set rep ladders across every movement in the
    /// supplied history, oldest first, keyed by `performerKey`. Capped to the most
    /// recent sessions so a long history costs a bounded walk.
    public static func generalRepLadders(recentSessions: [WorkoutSession],
                                         excluding session: WorkoutSession) -> [String: [[Int]]] {
        guard !recentSessions.isEmpty else { return [:] }
        var result: [String: [[Int]]] = [:]
        let window = recentSessions
            .filter { $0.id != session.id && $0.deletedAt == nil }
            .sorted { $0.date < $1.date }
            .suffix(generalHistoryWindow)
        for past in window {
            var byPerformer: [String: [Int]] = [:]
            for set in past.orderedSets where !set.isWarmup && set.reps > 0 {
                let key = set.isOwnerSet ? performerKey(nil) : performerKey(set.performedBy?.id)
                byPerformer[key, default: []].append(set.reps)
            }
            for (key, reps) in byPerformer where !reps.isEmpty {
                result[key, default: []].append(reps)
            }
        }
        return result
    }

    /// Enough sessions to establish a pattern without walking a long history on
    /// every structural change. Matches `WorkoutPlanPartnerHistory`.
    private static let generalHistoryWindow = 20

    private static func plannedSetCount(session: WorkoutSession) -> Int {
        session.plannedRepLadder.isEmpty ? 0 : session.plannedRepLadder.count
    }

    private static func setPerformedBy(_ set: SetEntry, performerID: UUID?) -> Bool {
        guard let performerID else { return set.isOwnerSet }
        return set.performedBy?.id == performerID
    }

    private static func performerRef(_ p: Person?) -> PerformerRef? {
        guard let p else { return nil }
        return PerformerRef(personID: p.id, isMe: p.isMe, name: p.name)
    }

    private static func setDisplay(_ set: SetEntry) -> SetDisplay {
        SetDisplay(
            setID: set.id,
            weight: set.weight,
            reps: set.reps,
            rpe: set.rpe,
            isWarmup: set.isWarmup,
            usesBodyweight: set.usesBodyweight,
            isOwnerSet: set.isOwnerSet,
            performedBy: performerRef(set.performedBy),
            isAllTimePR: false
        )
    }
}
