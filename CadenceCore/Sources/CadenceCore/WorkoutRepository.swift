import Foundation
#if canImport(SwiftData)
import SwiftData
#endif

public enum ExerciseCreationError: LocalizedError, Equatable {
    case emptyName
    case nameAlreadyExists

    public var errorDescription: String? {
        switch self {
        case .emptyName:
            return String(localized: "Enter an exercise name.", bundle: .module)
        case .nameAlreadyExists:
            return String(localized: "An exercise with this name already exists.", bundle: .module)
        }
    }
}

/// High-level data operations over the SwiftData store. Written once here so
/// both app targets (and tests) share identical logging/PR/import behavior.
/// Operations are synchronous and run on the context's actor (typically main).
public enum WorkoutRepository {

    /// The most recent prior session's working sets for an exercise (FR-1.3),
    /// excluding the given session. Returns sets in logged order. Pure
    /// (in-memory) lookups kept outside the SwiftData guard below so
    /// `WatchStrengthFlowModel` (CadenceWorkoutFeatures) can call them without
    /// requiring a ModelContext, on any platform.
    public static func lastTimeSets(for exercise: Exercise,
                                    excluding session: WorkoutSession?) -> [SetEntry] {
        lastTimeSets(for: exercise, performedBy: nil, excluding: session)
    }

    /// The most recent prior session's working sets for an exercise by performer,
    /// excluding the given session. nil / an owner `Person` means the device owner.
    public static func lastTimeSets(for exercise: Exercise,
                                    performedBy person: Person?,
                                    excluding session: WorkoutSession?) -> [SetEntry] {
        let sets = (exercise.sets ?? []).filter {
            $0.session?.id != session?.id && set($0, wasPerformedBy: person)
        }
        // Group by session, pick the most recent session by date.
        let grouped = Dictionary(grouping: sets) { $0.session?.id ?? UUID() }
        let mostRecent = grouped.values.max { a, b in
            (a.first?.session?.date ?? .distantPast) < (b.first?.session?.date ?? .distantPast)
        }
        return (mostRecent ?? []).sorted { $0.order < $1.order }
    }

    /// The literal last completed non-warmup set of the performer's most recent
    /// prior session for the exercise, with exact canonical reps and load.
    public static func lastWorkingSet(for exercise: Exercise,
                                      performedBy person: Person?,
                                      excluding session: WorkoutSession?) -> SetSample? {
        lastTimeSets(for: exercise, performedBy: person, excluding: session)
            .last { !$0.isWarmup && $0.reps > 0 }
            .map { SetSample.from($0) }
    }

    private static func set(_ set: SetEntry, wasPerformedBy person: Person?) -> Bool {
        guard let person, !person.isMe else { return set.isOwnerSet }
        return set.performedBy?.id == person.id
    }

    /// First prior working weight for the performer, mirroring the owner-only
    /// default used by the logger while allowing partner-attributed history.
    public static func firstWorkingSetWeight(for exercise: Exercise,
                                             performedBy person: Person?,
                                             excluding session: WorkoutSession?) -> Double? {
        lastTimeSets(for: exercise, performedBy: person, excluding: session)
            .first { !$0.isWarmup && $0.weight > 0 }?
            .weight
    }

    /// Working-set rep ladders (one `[Int]` per prior session) for an exercise,
    /// scoped to a performer. Ordered oldest first so the last element is the most
    /// recent.
    public static func repLadderHistory(for exercise: Exercise,
                                        performedBy person: Person?,
                                        excluding session: WorkoutSession?) -> [[Int]] {
        let sets = (exercise.sets ?? []).filter {
            $0.session?.id != session?.id && !$0.isWarmup && set($0, wasPerformedBy: person)
        }
        let grouped = Dictionary(grouping: sets) { $0.session?.id ?? UUID() }
        let sessions = Array(grouped.values)
            .sorted { ($0.first?.session?.date ?? .distantPast) < ($1.first?.session?.date ?? .distantPast) }
        return sessions.map { sessionSets in
            sessionSets.sorted { $0.order < $1.order }.map { $0.reps }
        }
    }

    /// Current PR value for an exercise under the rule, optionally excluding a
    /// session (so we can ask "is this set a PR vs everything before it").
    /// Uses effective load for calculations.
    public static func currentPR(for exercise: Exercise,
                                 rule: PRRule,
                                 formula: OneRepMaxFormula,
                                 excluding session: WorkoutSession? = nil) -> Double? {
        let samples = (exercise.sets ?? [])
            .filter { (session == nil || $0.session?.id != session?.id) && $0.isOwnerSet }
            .map { SetSample.from($0) }
        return PRCalculator.best(samples, rule: rule, formula: formula)
    }

    public struct TrendPoint: Identifiable, Sendable, Equatable {
        public var date: Date
        public var value: Double
        public var id: Date { date }

        public init(date: Date, value: Double) {
            self.date = date
            self.value = value
        }
    }

    /// Best metric per training day for an exercise, ascending by date (FR-5.1).
    /// Each point is the best working-set value that day under the rule.
    /// Uses effective load for calculations.
    public static func trendSeries(for exercise: Exercise,
                                   rule: PRRule,
                                   formula: OneRepMaxFormula,
                                   calendar: Calendar = .current) -> [TrendPoint] {
        let sets = (exercise.sets ?? []).filter { !$0.isWarmup && $0.reps > 0 && $0.effectiveLoadKg > 0 && $0.isOwnerSet }
        let byDay = Dictionary(grouping: sets) { calendar.startOfDay(for: $0.completedAt) }
        return byDay.map { day, daySets in
            let samples = daySets.map { SetSample.from($0) }
            let best = PRCalculator.best(samples, rule: rule, formula: formula) ?? 0
            return TrendPoint(date: day, value: best)
        }
        .sorted { $0.date < $1.date }
    }

    /// The progressive PR history for an exercise: each point that set a new
    /// all-time record under the rule, ascending by date (FR-5.2).
    /// Uses effective load for calculations.
    public static func prTimeline(for exercise: Exercise,
                                  rule: PRRule,
                                  formula: OneRepMaxFormula) -> [TrendPoint] {
        let samples = (exercise.sets ?? [])
            .filter { $0.isOwnerSet }
            .map { SetSample.from($0) }
            .filter { !$0.isWarmup && $0.reps > 0 && $0.weight > 0 }
            .sorted { $0.date < $1.date }
        var result: [TrendPoint] = []
        var best = -Double.greatestFiniteMagnitude
        for s in samples {
            let v = PRCalculator.metric(s, rule: rule, formula: formula)
            if v > best + 1e-9 {
                best = v
                result.append(TrendPoint(date: s.date, value: v))
            }
        }
        return result
    }
}

#if canImport(SwiftData)
extension WorkoutRepository {

    // MARK: Seeding (FR-1.1)

    /// Ensures every built-in exercise is present, adding any that are missing
    /// and backfilling facets/keywords on older built-ins (field-testing §03).
    /// Idempotent and never touches custom exercises, so existing stores upgrade
    /// to the larger catalog without duplicating user entries. Returns whether
    /// anything changed.
    @discardableResult
    public static func seedStarterLibraryIfNeeded(_ context: ModelContext) throws -> Bool {
        // First collapse any duplicate built-in rows a prior seed created (e.g. the
        // empty "Handstand Push-Up" stub alongside the full "Handstand Push-Ups").
        var changed = try collapseDuplicateBuiltInExercises(context)

        // Phase 2: delete built-in exercises removed from the curated catalog so
        // stale rows (no template, no image, no instructions) don't linger in the
        // picker. Sets attached to these rows keep the stale exercise reference in
        // history (it won't cascade-delete), but the exercise itself is purged.
        let starterNames = Set(ExerciseLibrary.starter.map { $0.name.lowercased() })
        let builtIns = try allExercises(context).filter { !$0.isCustom }
        for ex in builtIns where !starterNames.contains(ex.name.lowercased()) {
            context.delete(ex)
            changed = true
        }

        let existing = try allExercises(context)
        var byName: [String: Exercise] = [:]
        for ex in existing { byName[ex.name.lowercased()] = ex }

        // DB++ adoption phase 3: bring every stored row onto the canonical
        // `MuscleGroup` vocabulary. Runs for custom exercises too, since a user's
        // own movement written as "quads" must keep counting.
        if canonicalizeStoredMuscleIDs(existing) { changed = true }

        for t in ExerciseLibrary.starter {
            if let ex = byName[t.name.lowercased()] {
                guard !ex.isCustom else { continue }
                // Backfill or refresh derived facets on a pre-facets built-in
                // (e.g. the legacy 25). A row can have a non-empty old keyword
                // blob while still missing the newer muscle fields, so compare
                // the complete catalog definition rather than checking only for
                // emptiness.
                if ex.searchKeywords != t.searchKeywords
                    || ex.primaryMuscles != t.primaryMuscles
                    || ex.secondaryMuscles != t.secondaryMuscles {
                    ex.categoryValue = t.category
                    ex.equipmentValue = t.equipment
                    ex.isLateral = t.isLateral
                    ex.mechanicsValue = t.mechanics
                    ex.forceValue = t.force
                    ex.primaryMuscles = t.primaryMuscles
                    ex.secondaryMuscles = t.secondaryMuscles
                    ex.muscleGroups = t.muscleGroups
                    ex.searchKeywords = t.searchKeywords
                    ex.updatedAt = Date()
                    changed = true
                }
                // Backfill P2 (CC0 library) facets on already-faceted built-ins so
                // existing installs gain public-domain instructions/images/level.
                if ex.instructions.isEmpty, !t.instructions.isEmpty {
                    ex.instructions = t.instructions
                    ex.updatedAt = Date(); changed = true
                }
                if ex.imageName == nil, let img = t.imageName {
                    ex.imageName = img
                    ex.updatedAt = Date(); changed = true
                }
                if ex.level == nil, let lvl = t.level {
                    ex.level = lvl
                    ex.updatedAt = Date(); changed = true
                }
                // DB++ annotation: muscle roles, volume eligibility and movement
                // classification are refreshed from the template unconditionally,
                // because a data refresh must be able to correct a previous
                // annotation. `updatedAt` moves only when a value actually changed,
                // so a second run is a no-op.
                if applyAnnotation(of: t, to: ex) { changed = true }

                // Backfill load accounting defaults on built-in exercises.
                if ex.loadAccountingMode == nil, !ex.loadAccountingUserOverride {
                    if let mode = Exercise.defaultLoadAccountingMode(equipment: ex.equipmentValue,
                                                                      isLateral: ex.isLateral,
                                                                      name: ex.name) {
                        ex.loadAccountingModeValue = mode
                        ex.updatedAt = Date(); changed = true
                    }
                    if ex.equipmentValue == .barbell && ex.defaultBarWeightKg == 0 {
                        ex.defaultBarWeightKg = Exercise.defaultBarWeightKg
                        ex.updatedAt = Date(); changed = true
                    }
                }
            } else {
                context.insert(ExerciseLibrary.makeExercise(from: t))
                changed = true
            }
        }
        if try collapseCustomExerciseAliasesIntoBuiltIns(context) {
            changed = true
        }
        if changed { try context.save() }
        return changed
    }

    /// Rewrites any stored muscle id that is not already a `MuscleGroup` raw value
    /// onto the canonical vocabulary, for built-in and custom rows alike.
    ///
    /// The pre-migration ids are preserved in the legacy `muscleGroups` tag field
    /// before anything is rewritten, so nothing the user entered is destroyed and
    /// the migration stays reversible (decision D7). Idempotent: a row whose ids are
    /// already canonical is left untouched, including its `updatedAt`.
    @discardableResult
    static func canonicalizeStoredMuscleIDs(_ exercises: [Exercise]) -> Bool {
        var changed = false
        for ex in exercises {
            let stored = ex.primaryMuscles + ex.secondaryMuscles
            guard stored.contains(where: { MuscleGroup(rawValue: $0) == nil }) else { continue }

            if ex.muscleGroups.isEmpty { ex.muscleGroups = stored }
            let primary = MuscleGroup.canonicalize(ex.primaryMuscles)
            let secondary = MuscleGroup.canonicalize(ex.secondaryMuscles)
                .filter { !primary.contains($0) }
            ex.primaryMuscles = primary.map(\.rawValue)
            ex.secondaryMuscles = secondary.map(\.rawValue)
            ex.searchKeywords = ExerciseSearch.keywords(
                name: ex.name, equipment: ex.equipmentValue, isLateral: ex.isLateral,
                force: ex.forceValue, mechanics: ex.mechanicsValue,
                primaryMuscles: ex.primaryMuscles, secondaryMuscles: ex.secondaryMuscles,
                trainingTypes: ex.trainingTypes, sportContexts: ex.sportContexts,
                category: ex.categoryValue)
            ex.updatedAt = Date()
            changed = true
        }
        return changed
    }

    /// Copies a template's DB++ annotation onto a built-in row. Returns whether
    /// anything actually changed, so an idempotent re-run reports no change.
    @discardableResult
    static func applyAnnotation(of t: ExerciseTemplate, to ex: Exercise) -> Bool {
        var changed = false
        func assign<T: Equatable>(_ new: T, _ current: T, _ apply: (T) -> Void) {
            guard new != current else { return }
            apply(new)
            changed = true
        }
        assign(t.directMuscles, ex.directMuscles) { ex.directMuscles = $0 }
        assign(t.indirectMuscles, ex.indirectMuscles) { ex.indirectMuscles = $0 }
        assign(t.stabilizerMuscles, ex.stabilizerMuscles) { ex.stabilizerMuscles = $0 }
        assign(t.trainingTypes, ex.trainingTypes) { ex.trainingTypes = $0 }
        assign(t.modalities, ex.modalities) { ex.modalities = $0 }
        assign(t.sportContexts, ex.sportContexts) { ex.sportContexts = $0 }
        assign(t.movementPatternIDs, ex.movementPatternIDs) { ex.movementPatternIDs = $0 }
        assign(t.volumeEligible, ex.volumeEligible) { ex.volumeEligible = $0 }
        assign(t.annotationConfidence, ex.annotationConfidenceValue) { ex.annotationConfidenceValue = $0 }
        assign(t.sourceExerciseID, ex.sourceExerciseID) { ex.sourceExerciseID = $0 }
        assign(t.requiredSetup, ex.storedRequiredSetup) { ex.requiredSetup = $0 }
        // The annotation is also the authority on which muscles the movement
        // trains, so a stale primary/secondary list is corrected with it.
        let musclesChanged = t.primaryMuscles != ex.primaryMuscles
            || t.secondaryMuscles != ex.secondaryMuscles
        assign(t.primaryMuscles, ex.primaryMuscles) { ex.primaryMuscles = $0 }
        assign(t.secondaryMuscles, ex.secondaryMuscles) { ex.secondaryMuscles = $0 }
        if musclesChanged {
            ex.searchKeywords = ExerciseSearch.keywords(
                name: ex.name, equipment: ex.equipmentValue, isLateral: ex.isLateral,
                force: ex.forceValue, mechanics: ex.mechanicsValue,
                primaryMuscles: ex.primaryMuscles, secondaryMuscles: ex.secondaryMuscles,
                trainingTypes: ex.trainingTypes, sportContexts: ex.sportContexts,
                category: ex.categoryValue)
        }
        if changed { ex.updatedAt = Date() }
        return changed
    }

    /// Collapses duplicate **built-in** exercise rows that differ only by spelling
    /// (singular/plural, hyphen) — same `ExerciseLibrary.dedupKey`. Keeps the row
    /// with the canonical library name (else the richest, then the oldest), repoints
    /// its logged sets and favorite flag onto the survivor, and deletes the losers so
    /// history is preserved. Never touches custom exercises. Idempotent.
    @discardableResult
    static func collapseDuplicateBuiltInExercises(_ context: ModelContext) throws -> Bool {
        let builtIns = try allExercises(context).filter { !$0.isCustom }
        var groups: [String: [Exercise]] = [:]
        for ex in builtIns { groups[ExerciseLibrary.dedupKey(ex.name), default: []].append(ex) }

        let canonical = Set(ExerciseLibrary.starter.map { $0.name.lowercased() })
        var changed = false
        for (_, rows) in groups where rows.count > 1 {
            let survivor = rows.max { a, b in
                let ca = canonical.contains(a.name.lowercased()) ? 1 : 0
                let cb = canonical.contains(b.name.lowercased()) ? 1 : 0
                if ca != cb { return ca < cb }
                if a.instructions.count != b.instructions.count {
                    return a.instructions.count < b.instructions.count
                }
                return a.createdAt > b.createdAt   // older row wins on a full tie
            }!
            for loser in rows where loser.id != survivor.id {
                // Preserve the richer content on the survivor before dropping the twin.
                if survivor.instructions.isEmpty, !loser.instructions.isEmpty {
                    survivor.instructions = loser.instructions
                }
                if survivor.imageName == nil { survivor.imageName = loser.imageName }
                if survivor.level == nil { survivor.level = loser.level }
                if survivor.requiredSetup.isEmpty, !loser.requiredSetup.isEmpty {
                    survivor.requiredSetup = loser.requiredSetup
                }
                for set in (loser.sets ?? []) { set.exercise = survivor }
                if loser.isFavorite { survivor.isFavorite = true }
                survivor.updatedAt = Date()
                context.delete(loser)
                changed = true
            }
        }
        if changed { try context.save() }
        return changed
    }

    /// Repairs custom rows that were accidentally created for known built-ins
    /// under common aliases (for example "Lateral Raise" or singular
    /// "Tricep Pushdown"). Only empty custom definitions are touched; user-defined
    /// customs with muscles remain user-owned.
    @discardableResult
    static func collapseCustomExerciseAliasesIntoBuiltIns(_ context: ModelContext) throws -> Bool {
        var all = try allExercises(context)
        var changed = false
        for custom in all where custom.isCustom && custom.primaryMuscles.isEmpty {
            guard let template = ExerciseLibrary.template(matching: custom.name) else { continue }
            let builtIn = try ensureBuiltInExercise(from: template, in: context, allExercises: &all)
            _ = try reassignExerciseReferences(from: custom, into: builtIn, in: context)
            all.removeAll { $0.id == custom.id }
            changed = true
        }
        if changed { try context.save() }
        return changed
    }

    private static func ensureBuiltInExercise(from template: ExerciseTemplate,
                                              in context: ModelContext,
                                              allExercises: inout [Exercise]) throws -> Exercise {
        if let existing = allExercises.first(where: {
            !$0.isCustom && $0.name.compare(template.name, options: .caseInsensitive) == .orderedSame
        }) {
            return existing
        }
        let exercise = ExerciseLibrary.makeExercise(from: template)
        context.insert(exercise)
        allExercises.append(exercise)
        return exercise
    }

    private static func reassignExerciseReferences(from custom: Exercise,
                                                   into builtIn: Exercise,
                                                   in context: ModelContext) throws -> Int {
        let allSessions = try context.fetch(FetchDescriptor<WorkoutSession>())
        var moved = 0
        for session in allSessions {
            guard let sets = session.sets else { continue }
            for set in sets where set.exercise?.id == custom.id {
                set.exercise = builtIn
                set.updatedAt = Date()
                moved += 1
            }
            var names = session.plannedExerciseNames
            if let idx = names.firstIndex(of: custom.name) {
                names[idx] = builtIn.name
                var seen = Set<String>()
                names = names.filter { seen.insert($0).inserted }
                session.plannedExerciseNames = names
            }
            session.updatedAt = Date()
        }
        if custom.isFavorite { builtIn.isFavorite = true }
        builtIn.updatedAt = Date()
        context.delete(custom)
        return moved
    }

    // MARK: Exercises (FR-1.1)

    public static func allExercises(_ context: ModelContext) throws -> [Exercise] {
        try context.fetch(FetchDescriptor<Exercise>(sortBy: [SortDescriptor(\.name)]))
    }

    /// Bounded lookup for the handful of movements in a workout plan. Runs
    /// one indexed predicate instead of materializing the whole catalog on the
    /// main actor for every set-log refresh.
    public static func exercises(named names: [String], in context: ModelContext) throws -> [Exercise] {
        let canonical = Set(names.map { ExerciseLibrary.template(matching: $0)?.name ?? $0 })
        guard !canonical.isEmpty else { return [] }
        let requested = Array(canonical)
        return try context.fetch(FetchDescriptor<Exercise>(
            predicate: #Predicate { requested.contains($0.name) }))
    }

    /// Ranked, keyword-aware exercise search (field-testing §03): matches name,
    /// equipment ("cable"), muscle synonyms ("lats"/"pecs"), and force ("push").
    public static func searchExercises(_ query: String, in context: ModelContext) throws -> [Exercise] {
        ExerciseSearch.rank(query, over: try allExercises(context))
    }

    /// The most recently used distinct exercises from the user's workout history
    /// (Recents tab). Returns up to `limit` exercises ordered by recency.
    /// Uses a fetchLimit to avoid pulling every set ever logged. The cap is set
    /// to the most recent 200 sets — ~30+ sessions of distinct-exercise coverage,
    /// identical "last used" results in practice, but ~10x cheaper than scanning
    /// 2000 rows on the watch's slow CPU (watch strength latency fix).
    public static func recentlyUsedExercises(_ context: ModelContext, limit: Int = 25) throws -> [Exercise] {
        var desc = FetchDescriptor<SetEntry>(sortBy: [SortDescriptor(\.completedAt, order: .reverse)])
        desc.fetchLimit = 200
        let all = try context.fetch(desc)
        var seen = Set<UUID>()
        var result: [Exercise] = []
        for set in all {
            guard let exercise = set.exercise, seen.insert(exercise.id).inserted,
                  result.count < limit else { continue }
            result.append(exercise)
        }
        return result
    }

    /// Most frequently trained exercises in a bounded recent window. Used by
    /// Find's "For You" ordering so the first screen is not alphabetical.
    public static func frequentlyUsedExercises(_ context: ModelContext,
                                               limit: Int = 8,
                                               since: Date = Date().addingTimeInterval(-90 * 24 * 60 * 60))
    throws -> [Exercise] {
        let ids = try frequentlyUsedExerciseIDs(context, limit: limit, since: since)
        guard !ids.isEmpty else { return [] }
        let exercises = try context.fetch(FetchDescriptor<Exercise>(
            predicate: #Predicate { ids.contains($0.id) }))
        let byID = Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return ids.compactMap { byID[$0] }
    }

    /// Ranked exercise ids only: count the bounded recent SetEntry window via
    /// scalar cross-store identity fields so Find's catalog build never faults
    /// each set's session and exercise relations on the way in.
    public static func frequentlyUsedExerciseIDs(_ context: ModelContext,
                                                 limit: Int = 12,
                                                 since: Date = Date().addingTimeInterval(-90 * 24 * 60 * 60))
    throws -> [UUID] {
        guard limit > 0 else { return [] }
        var desc = FetchDescriptor<SetEntry>(
            predicate: #Predicate { $0.completedAt >= since },
            sortBy: [SortDescriptor(\.completedAt, order: .reverse)])
        desc.fetchLimit = 1_500
        let sets = try context.fetch(desc)
        var counts: [UUID: Int] = [:]
        var names: [UUID: String] = [:]
        for set in sets {
            guard set.session?.deletedAt == nil else { continue }
            guard let id = set.exerciseID ?? set.exercise?.id else { continue }
            counts[id, default: 0] += 1
            if names[id] == nil {
                names[id] = set.exerciseNameSnapshot ?? set.exercise?.name
            }
        }
        return counts.sorted { lhs, rhs in
            if lhs.value != rhs.value { return lhs.value > rhs.value }
            let leftName = names[lhs.key] ?? ""
            let rightName = names[rhs.key] ?? ""
            let comparison = leftName.localizedCaseInsensitiveCompare(rightName)
            if comparison != .orderedSame { return comparison == .orderedAscending }
            return lhs.key.uuidString < rhs.key.uuidString
        }
        .prefix(limit)
        .map(\.key)
    }

    /// Finds an existing exercise by case-insensitive name or creates a custom
    /// one. New customs carry any provided facets and derived search keywords
    /// (field-testing §03).
    @discardableResult
    public static func findOrCreateExercise(named name: String,
                                            category: ExerciseCategory? = nil,
                                            equipment: Equipment? = nil,
                                            isLateral: Bool = false,
                                            mechanics: Mechanics? = nil,
                                            force: Force? = nil,
                                            primaryMuscles: [String] = [],
                                            secondaryMuscles: [String] = [],
                                            in context: ModelContext) throws -> Exercise {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let template = ExerciseLibrary.template(matching: trimmed)
        let lookupNames = [trimmed] + (template.map { [$0.name] } ?? [])
        var all = try exercises(named: lookupNames, in: context)
        let boundedMatch = all.contains { exercise in
            exercise.name.compare(trimmed, options: .caseInsensitive) == .orderedSame
                || template.map {
                    exercise.name.compare($0.name, options: .caseInsensitive) == .orderedSame
                } == true
        }
        if !boundedMatch {
            // Preserve case-insensitive duplicate prevention for legacy/custom
            // spellings not covered by the bounded canonical lookup.
            let full = try allExercises(context)
            if full.contains(where: {
                $0.name.compare(trimmed, options: .caseInsensitive) == .orderedSame
            }) {
                all = full
            }
        }
        if let existing = all.first(where: { $0.name.compare(trimmed, options: .caseInsensitive) == .orderedSame }) {
            if existing.isCustom, existing.primaryMuscles.isEmpty, let template {
                let builtIn = try ensureBuiltInExercise(from: template, in: context, allExercises: &all)
                _ = try reassignExerciseReferences(from: existing, into: builtIn, in: context)
                try context.save()
                return builtIn
            }
            if !existing.isCustom, let template, backfillBuiltIn(existing, from: template) {
                try context.save()
            }
            return existing
        }
        if let template,
           let existing = all.first(where: {
               !$0.isCustom && $0.name.compare(template.name, options: .caseInsensitive) == .orderedSame
           }) {
            if backfillBuiltIn(existing, from: template) {
                try context.save()
            }
            return existing
        }
        // Backfill facets from the built-in catalog when the caller didn't supply
        // them and the name matches a known movement, so body-part coverage and
        // bodyweight detection work even for movements materialized by name (plan
        // launches, reuse) before the library is fully seeded. An exact built-in
        // is therefore not "custom".
        let resolvedCategory = category ?? template?.category
        let resolvedEquipment = equipment ?? template?.equipment
        let resolvedLateral = isLateral || (template?.isLateral ?? false)
        let resolvedMechanics = mechanics ?? template?.mechanics
        let resolvedForce = force ?? template?.force
        let resolvedPrimary: [String]
        if !primaryMuscles.isEmpty {
            resolvedPrimary = primaryMuscles
        } else if let tp = template?.primaryMuscles, !tp.isEmpty {
            resolvedPrimary = tp
        } else if let cat = resolvedCategory {
            resolvedPrimary = MuscleGroup.defaults(forCategory: cat).map(\.rawValue)
        } else {
            resolvedPrimary = []
        }
        let resolvedSecondary: [String]
        if !secondaryMuscles.isEmpty {
            resolvedSecondary = secondaryMuscles
        } else if let tp = template?.secondaryMuscles, !tp.isEmpty {
            resolvedSecondary = tp
        } else {
            resolvedSecondary = []
        }
        let resolvedName = template?.name ?? trimmed
        let ex: Exercise
        if let template {
            // A built-in created by name (plan launch, routine reuse, preview)
            // must carry the catalog's bundled image, instructions and DB++
            // roles immediately, not wait for a later seed pass.
            ex = ExerciseLibrary.makeExercise(from: template)
            if let category { ex.categoryValue = category }
            if let equipment { ex.equipmentValue = equipment }
            if isLateral { ex.isLateral = true }
            if let mechanics { ex.mechanicsValue = mechanics }
            if let force { ex.forceValue = force }
            // Preserve the pre-existing resolution semantics: load-accounting
            // defaults are applied by seedStarterLibraryIfNeeded, not when a
            // plan/routine resolves a movement by name.
            ex.loadAccountingMode = nil
            ex.defaultBarWeightKg = 0
            if !primaryMuscles.isEmpty || !secondaryMuscles.isEmpty {
                let primary = primaryMuscles.isEmpty ? ex.primaryMuscles : primaryMuscles
                let secondary = secondaryMuscles.isEmpty ? ex.secondaryMuscles : secondaryMuscles
                ex.primaryMuscles = primary
                ex.secondaryMuscles = secondary
                ex.muscleGroups = primary + secondary
            }
            ex.searchKeywords = ExerciseSearch.keywords(
                name: resolvedName, equipment: ex.equipmentValue,
                isLateral: ex.isLateral, force: ex.forceValue,
                mechanics: ex.mechanicsValue,
                primaryMuscles: ex.primaryMuscles,
                secondaryMuscles: ex.secondaryMuscles,
                trainingTypes: ex.trainingTypes,
                sportContexts: ex.sportContexts,
                category: ex.categoryValue)
        } else {
            let keywords = ExerciseSearch.keywords(name: resolvedName, equipment: resolvedEquipment, isLateral: resolvedLateral,
                                                   force: resolvedForce, mechanics: resolvedMechanics,
                                                   primaryMuscles: resolvedPrimary, secondaryMuscles: resolvedSecondary,
                                                   trainingTypes: template?.trainingTypes ?? [],
                                                   sportContexts: template?.sportContexts ?? [],
                                                   category: resolvedCategory)
            ex = Exercise(name: resolvedName, category: resolvedCategory, muscleGroups: resolvedPrimary + resolvedSecondary,
                          isCustom: template == nil, equipment: resolvedEquipment, isLateral: resolvedLateral,
                          mechanics: resolvedMechanics, force: resolvedForce,
                          primaryMuscles: resolvedPrimary, secondaryMuscles: resolvedSecondary,
                          searchKeywords: keywords)
        }
        context.insert(ex)
        try context.save()
        return ex
    }

    /// Repairs an older built-in row that was created by name before the
    /// catalog carried images/instructions/roles (SPEC §9.5 data path).
    @discardableResult
    private static func backfillBuiltIn(_ exercise: Exercise,
                                        from template: ExerciseTemplate) -> Bool {
        var changed = false
        if exercise.instructions.isEmpty, !template.instructions.isEmpty {
            exercise.instructions = template.instructions
            changed = true
        }
        if exercise.imageName == nil, let imageName = template.imageName {
            exercise.imageName = imageName
            changed = true
        }
        if exercise.level == nil, let level = template.level {
            exercise.level = level
            changed = true
        }
        if applyAnnotation(of: template, to: exercise) { changed = true }
        if changed { exercise.updatedAt = Date() }
        return changed
    }

    /// Updates facets on a custom exercise (Phase 5). Only custom exercises can be
    /// edited — built-in exercises get their facets from templates. Rebuilds search
    /// keywords from the new facets so the exercise remains searchable.
    @discardableResult
    public static func updateExercise(_ exercise: Exercise,
                                      category: ExerciseCategory? = nil,
                                      equipment: Equipment? = nil,
                                      mechanics: Mechanics? = nil,
                                      force: Force? = nil,
                                      primaryMuscles: [String] = [],
                                      secondaryMuscles: [String] = [],
                                      name: String? = nil,
                                      instructions: [String]? = nil,
                                      customPhotoData: [Data]? = nil,
                                      in context: ModelContext) throws -> Exercise {
        guard exercise.isCustom else { return exercise }
        if let name {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { exercise.name = trimmed }
        }
        exercise.categoryValue = category
        exercise.equipmentValue = equipment
        exercise.mechanicsValue = mechanics
        exercise.forceValue = force
        exercise.primaryMuscles = primaryMuscles
        exercise.secondaryMuscles = secondaryMuscles
        exercise.muscleGroups = primaryMuscles + secondaryMuscles
        // Keep the direct/indirect role split in step with the edited muscles:
        // coverage diagrams and routine totals read these fields first.
        let primaryGroups = MuscleGroup.canonicalize(primaryMuscles)
        exercise.directMuscles = primaryGroups
        exercise.indirectMuscles = MuscleGroup.canonicalize(secondaryMuscles)
            .filter { !primaryGroups.contains($0) }
        if let instructions {
            exercise.instructions = instructions
        }
        if let customPhotoData {
            exercise.customPhotoData1 = customPhotoData.first
            exercise.customPhotoData2 = customPhotoData.dropFirst().first
        }
        exercise.searchKeywords = ExerciseSearch.keywords(
            name: exercise.name, equipment: equipment, isLateral: exercise.isLateral,
            force: force, mechanics: mechanics,
            primaryMuscles: primaryMuscles, secondaryMuscles: secondaryMuscles,
            trainingTypes: exercise.trainingTypes, sportContexts: exercise.sportContexts,
            category: exercise.categoryValue)
        exercise.updatedAt = Date()
        try context.save()
        return exercise
    }

    /// Creates an owner-authored movement. Unlike `findOrCreateExercise`, this
    /// never resolves a name to a built-in template: the author explicitly chose
    /// New, so their description, muscle roles, and up to two photos must stay
    /// attached to a custom row. A duplicate name is rejected rather than
    /// silently returning someone else's definition.
    @discardableResult
    public static func createCustomExercise(named name: String,
                                            category: ExerciseCategory? = nil,
                                            equipment: Equipment? = nil,
                                            mechanics: Mechanics? = nil,
                                            force: Force? = nil,
                                            primaryMuscles: [String] = [],
                                            secondaryMuscles: [String] = [],
                                            instructions: [String] = [],
                                            customPhotoData: [Data] = [],
                                            in context: ModelContext) throws -> Exercise {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ExerciseCreationError.emptyName }
        if ExerciseLibrary.template(matching: trimmed) != nil {
            throw ExerciseCreationError.nameAlreadyExists
        }
        let existing = try allExercises(context)
        if existing.contains(where: {
            $0.name.compare(trimmed, options: .caseInsensitive) == .orderedSame
        }) {
            throw ExerciseCreationError.nameAlreadyExists
        }
        let primary = MuscleGroup.canonicalize(primaryMuscles).map(\.rawValue)
        let secondary = MuscleGroup.canonicalize(secondaryMuscles)
            .filter { !MuscleGroup.canonicalize(primary).contains($0) }
            .map(\.rawValue)
        let keywords = ExerciseSearch.keywords(
            name: trimmed, equipment: equipment, isLateral: false,
            force: force, mechanics: mechanics,
            primaryMuscles: primary, secondaryMuscles: secondary,
            trainingTypes: [], sportContexts: [], category: category)
        let exercise = Exercise(
            name: trimmed, category: category, muscleGroups: primary + secondary,
            isCustom: true, equipment: equipment, mechanics: mechanics, force: force,
            primaryMuscles: primary, secondaryMuscles: secondary,
            searchKeywords: keywords, instructions: instructions,
            customPhotoData1: customPhotoData.first,
            customPhotoData2: customPhotoData.dropFirst().first,
            directMuscles: MuscleGroup.canonicalize(primary),
            indirectMuscles: MuscleGroup.canonicalize(secondary))
        context.insert(exercise)
        try context.save()
        return exercise
    }

    // MARK: Sessions & sets (FR-1.1, FR-1.2)

    /// `isLogged` flags a workout entered manually after the fact (feedback batch 6/7):
    /// it lands in history identically to a live one but carries the "Logged" tag and
    /// no live HR/clock. Additive default keeps live callers unchanged.
    @discardableResult
    public static func createSession(title: String = "Workout",
                                      date: Date = Date(),
                                      isLogged: Bool = false,
                                      partnerIDs: [String] = [],
                                      in context: ModelContext) throws -> WorkoutSession {
        let s = WorkoutSession(title: title, date: date, isLogged: isLogged)
        s.activePartnerIDs = partnerIDs
        context.insert(s)
        try context.save()
        return s
    }

    public static func allSessions(_ context: ModelContext) throws -> [WorkoutSession] {
        try context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        ))
    }

    // MARK: Health restore (H4)

    /// Applies a previously planned Health restore. The operation is deliberately
    /// separate from planning: callers can show the exact counts and conflict
    /// policy before mutating the local store. Partner sets already in the local
    /// store are preserved when owner sets are replaced.
    @discardableResult
    public static func applyHealthRestore(_ plan: HealthRestorePlan,
                                          in context: ModelContext) throws -> HealthRestoreApplyReport {
        var inserted = 0
        var replaced = 0
        var skipped = 0
        var summariesOnly = 0
        var deleted = 0
        let sessions = try context.fetch(FetchDescriptor<WorkoutSession>())
        let cardio = try context.fetch(FetchDescriptor<CardioWorkout>())
        let assessments = try context.fetch(FetchDescriptor<Assessment>())

        for operation in plan.operations {
            guard operation.action != .skip else {
                skipped += 1
                continue
            }
            switch operation.object {
            case .deleted(let healthObjectID):
                let now = Date()
                var changed = false
                for session in sessions where session.healthKitWorkoutUUID == healthObjectID {
                    if session.deletedAt == nil {
                        session.deletedAt = now
                        session.updatedAt = now
                        changed = true
                    }
                }
                for row in cardio where row.healthKitWorkoutUUID == healthObjectID {
                    if row.deletedAt == nil {
                        row.deletedAt = now
                        row.updatedAt = now
                        changed = true
                    }
                }
                if changed { deleted += 1 } else { skipped += 1 }
            case .strength(let summary, let healthObjectID, _):
                let existing = sessions.first { $0.id == summary.id }
                let title = summary.metadata[CladironHealthBackup.titleKey] ?? "Strength workout"
                let session = existing ?? WorkoutSession(id: summary.id, title: title,
                                                          date: summary.start)
                if let existing {
                    for set in existing.orderedSets where set.isOwnerSet {
                        context.delete(set)
                    }
                    replaced += 1
                } else {
                    context.insert(session)
                    inserted += 1
                }
                session.title = title
                session.date = summary.start
                session.endedAt = summary.end
                session.healthKitWorkoutUUID = healthObjectID
                session.updatedAt = summary.updatedAt ?? summary.end
                if let notes = summary.metadata[CladironHealthBackup.notesKey] {
                    session.notes = notes
                }
                let payloads = try decodeOwnerSets(from: summary.metadata)
                for payload in payloads {
                    let exercise = try findOrCreateExercise(named: payload.exerciseName, in: context)
                    let entry = SetEntry(id: payload.id,
                                         weight: payload.weightKg,
                                         reps: payload.reps,
                                         order: payload.order,
                                         isWarmup: payload.isWarmup,
                                         usesBodyweight: payload.usesBodyweight,
                                         rpe: payload.rpe,
                                         note: payload.note,
                                         completedAt: payload.completedAt ?? summary.end,
                                         updatedAt: summary.updatedAt ?? summary.end,
                                         session: session,
                                         exercise: exercise,
                                         barWeightKg: payload.barWeightKg,
                                         loadMultiplier: payload.loadMultiplier,
                                         loadAccountingMode: payload.loadAccountingMode,
                                         exerciseKey: payload.exerciseKey,
                                         exerciseNameSnapshot: payload.exerciseName)
                    context.insert(entry)
                }
            case .legacySummary(let summary):
                let session = WorkoutSession(id: UUID(), title: "Strength workout",
                                              date: summary.start, endedAt: summary.end,
                                              healthKitWorkoutUUID: summary.healthObjectID,
                                              isLogged: true,
                                              updatedAt: summary.end)
                session.notes = "Saved before set-level backup. Sets weren't recorded in Health."
                context.insert(session)
                inserted += 1
                summariesOnly += 1
            case .cardio(let summary, let healthObjectID, let source):
                let existing = cardio.first { $0.id == summary.id }
                let row = existing ?? CardioWorkout(id: summary.id, type: summary.type,
                                                    start: summary.start, end: summary.end,
                                                    distance: summary.distanceMeters,
                                                    activeEnergy: summary.activeEnergyKcal,
                                                    source: source == .watch ? .watch : .iphone,
                                                    healthKitWorkoutUUID: healthObjectID,
                                                    customTitle: summary.customTitle,
                                                    updatedAt: summary.updatedAt ?? summary.end)
                if let existing {
                    for sample in existing.orderedHRSamples { context.delete(sample) }
                    for sample in existing.orderedRouteSamples { context.delete(sample) }
                    replaced += 1
                } else {
                    context.insert(row)
                    inserted += 1
                }
                row.typeValue = summary.type
                row.start = summary.start
                row.end = summary.end
                row.distance = summary.distanceMeters
                row.activeEnergy = summary.activeEnergyKcal
                row.sourceValue = source == .watch ? .watch : .iphone
                row.healthKitWorkoutUUID = healthObjectID
                row.customTitle = summary.customTitle
                row.updatedAt = summary.updatedAt ?? summary.end
                for sample in summary.hrSamples {
                    context.insert(HRSample(t: sample.t, bpm: sample.bpm, cardio: row))
                }
                for sample in summary.route {
                    context.insert(RouteSample(t: sample.t, lat: sample.lat, lon: sample.lon,
                                               elevation: sample.elevation, cardio: row))
                }
            case .assessment(let payload, let healthObjectID, _):
                let row = assessments.first { $0.id == payload.id }
                    ?? Assessment(id: payload.id, date: payload.date,
                                  kind: AssessmentKind(rawValue: payload.kind) ?? .pushupMax,
                                  value: payload.value, inputWeight: payload.inputWeight,
                                  inputReps: payload.inputReps, exerciseName: payload.exerciseName,
                                  protocolName: payload.protocolName, notes: payload.notes,
                                  updatedAt: payload.updatedAt, inputDistance: payload.inputDistance,
                                  inputTime: payload.inputTime, inputEndingHR: payload.inputEndingHR,
                                  inputAge: payload.inputAge, inputSex: payload.inputSex)
                if let current = assessments.first(where: { $0.id == payload.id }) {
                    current.date = payload.date
                    current.kind = payload.kind
                    current.value = payload.value
                    current.inputWeight = payload.inputWeight
                    current.inputReps = payload.inputReps
                    current.exerciseName = payload.exerciseName
                    current.protocolName = payload.protocolName
                    current.notes = payload.notes
                    current.updatedAt = payload.updatedAt
                    current.inputDistance = payload.inputDistance
                    current.inputTime = payload.inputTime
                    current.inputEndingHR = payload.inputEndingHR
                    current.inputAge = payload.inputAge
                    current.inputSex = payload.inputSex
                    _ = healthObjectID
                    replaced += 1
                } else {
                    context.insert(row)
                    inserted += 1
                }
            }
        }
        if !plan.operations.isEmpty { try context.save() }
        return HealthRestoreApplyReport(inserted: inserted, replaced: replaced,
                                        skipped: skipped, summariesOnly: summariesOnly,
                                        deleted: deleted)
    }

    private static func decodeOwnerSets(from metadata: [String: String]) throws -> [CladironHealthBackup.SetPayload] {
        guard let raw = metadata[CladironHealthBackup.ownerSetsKey],
              let data = raw.data(using: .utf8) else { return [] }
        return try JSONDecoder().decode([CladironHealthBackup.SetPayload].self, from: data)
    }

    /// The `limit` most recent non-deleted sessions, newest first. For callers
    /// that only look at recent history (the workout screen's 20-session rep
    /// pattern window, recent partners); `allSessions` materializes the whole
    /// training log on every call.
    public static func recentSessions(_ context: ModelContext, limit: Int) throws -> [WorkoutSession] {
        // A zero fetch limit means "no limit" to the store, not "none".
        guard limit > 0 else { return [] }
        var descriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return try context.fetch(descriptor)
    }

    /// Non-deleted sessions dated on or after `start`, newest first. Weekly
    /// accounting filters sets by their own timestamps, so callers pass a start
    /// with slack (a session begun late on the previous day can still carry
    /// sets inside the window).
    public static func sessions(since start: Date, in context: ModelContext) throws -> [WorkoutSession] {
        try context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.deletedAt == nil && $0.date >= start },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        ))
    }

    /// Appends a set to a session, assigning the next order index. Stamps
    /// `updatedAt` for sync (FR-9.2). `performedBy` attributes the set to a
    /// training partner (nil ⇒ the owner; field-testing §04).
    @discardableResult
    public static func addSet(to session: WorkoutSession,
                              exercise: Exercise,
                              weightKg: Double,
                              reps: Int,
                              rpe: Double? = nil,
                              isWarmup: Bool = false,
                              usesBodyweight: Bool = false,
                              note: String? = nil,
                              completedAt: Date = Date(),
                              performedBy: Person? = nil,
                              kind: SetKind = .working,
                              barWeightOverrideKg: Double? = nil,
                              in context: ModelContext) throws -> SetEntry {
        let nextOrder = (session.sets ?? []).map(\.order).max().map { $0 + 1 } ?? 0
        // Only snapshot load accounting when the exercise has an explicit mode set
        // (seeded or user-overridden). Legacy exercises without accounting produce
        // legacy sets where effectiveLoadKg = weight.
        let mode = exercise.loadAccountingModeValue
        let bar = barWeightOverrideKg ?? exercise.effectiveDefaultBarWeightKg
        let set = SetEntry(weight: weightKg, reps: reps, order: nextOrder,
                           isWarmup: isWarmup, usesBodyweight: usesBodyweight, rpe: rpe, note: note,
                           completedAt: completedAt, session: session, exercise: exercise,
                           performedBy: performedBy,
                           barWeightKg: mode != nil ? bar : 0,
                           loadMultiplier: 1.0,
                           loadAccountingMode: mode?.rawValue,
                           kind: kind)
        context.insert(set)
        session.updatedAt = Date()
        try context.save()
        return set
    }

    /// Starts a fresh session pre-populated with a past session's exercises (in
    /// order) but no sets, so the user logs anew (field-testing §04, decision
    /// #16 — replaces templates). Only the owner's exercises are carried over.
    @discardableResult
    public static func reuseSession(from past: WorkoutSession,
                                    date: Date = Date(),
                                    in context: ModelContext) throws -> WorkoutSession {
        let session = WorkoutSession(title: past.title, date: date)
        // Carry over every exercise anyone logged (in order) as planned names so a
        // partner's movements aren't dropped — "start from history" should include
        // the partner's work too, since the user often trains with the same partner
        // (feedback batch 3). The partners themselves are global `Person`s and stay
        // in the roster.
        session.plannedExerciseNames = past.exercisesInOrder.map(\.name)
        context.insert(session)
        try context.save()
        return session
    }

    /// Loads a past workout's movement plan into an active session without any
    /// completed sets. "Use Previous Workout" must leave every exercise empty so
    /// the user logs today's work. The past owner working sets become planned
    /// targets (reps + load), so the first "+"/dashed proposed row opens with
    /// exactly the numbers the user saw under "Last time".
    /// Returns the number of distinct exercises copied.
    @discardableResult
    public static func copyExercisePlan(from past: WorkoutSession,
                                        into session: WorkoutSession,
                                        in context: ModelContext) throws -> Int {
        var seen = Set<String>()
        let names = past.exercisesInOrder.map(\.name).filter {
            seen.insert($0.lowercased()).inserted
        }
        let ownerWorkingSets = past.orderedSets.filter { $0.isOwnerSet && !$0.isWarmup }
        let prescriptions = names.map { name -> PlannedExercisePrescription in
            let sets = ownerWorkingSets
                .filter { $0.exercise?.name.caseInsensitiveCompare(name) == .orderedSame }
                .sorted { $0.order < $1.order }
                .map { set in
                    PlannedSetPrescription(
                        sourceSetID: set.id,
                        targetReps: set.reps,
                        targetWeightKg: set.weight > 0 ? set.weight : nil,
                        targetRPE: set.rpe,
                        kind: set.kind)
                }
            return PlannedExercisePrescription(exerciseName: name, sets: sets)
        }
        session.plannedExerciseNames = names
        session.setPlannedPrescriptionsPreservingExerciseNames(prescriptions)
        if session.title.isEmpty || session.title == "Workout" {
            session.title = past.title
        }
        session.updatedAt = Date()
        try context.save()
        return names.count
    }

    /// Loads a built-in routine into an existing session ("Use a Workout
    /// Routine" in the empty Quick Lift state). Additive only: logged sets stay
    /// put, and a prescription the user already authored for a movement is
    /// never replaced. Missing movements gain planned cards from the plan's
    /// own target sets × reps, so the routine shows up as ghost rows.
    @discardableResult
    public static func apply(_ plan: WorkoutPlan,
                             to session: WorkoutSession,
                             repLadder: [Int]? = nil,
                             in context: ModelContext) throws -> Int {
        for name in plan.movementNames {
            _ = try findOrCreateExercise(named: name, in: context)
        }
        var prescriptions = session.plannedPrescriptions
        for name in plan.movementNames {
            let items = plan.items.filter {
                $0.movement.caseInsensitiveCompare(name) == .orderedSame
            }
            let prescribedSets = items.flatMap { item in
                Array(repeating: PlannedSetPrescription(
                    targetReps: item.reps ?? repLadder?.first ?? 10,
                    oneRepMaxPercent: item.loadPercentage),
                    count: max(1, item.targetSets ?? 1))
            }
            if let index = prescriptions.firstIndex(where: {
                $0.exerciseName.caseInsensitiveCompare(name) == .orderedSame
            }) {
                if prescriptions[index].sets.isEmpty, !prescribedSets.isEmpty {
                    prescriptions[index].sets = prescribedSets
                }
            } else {
                prescriptions.append(
                    PlannedExercisePrescription(exerciseName: name, sets: prescribedSets))
            }
        }
        session.setPlannedPrescriptionsPreservingExerciseNames(prescriptions)
        session.planKey = plan.id
        if let repLadder, !repLadder.isEmpty { session.plannedRepLadder = repLadder }
        if session.title.isEmpty || session.title == "Workout" {
            session.title = plan.displayTitle
        }
        session.updatedAt = Date()
        try context.save()
        return plan.movementNames.count
    }

    /// Copies a full past workout — its owner exercises AND sets (weight/reps/
    /// RPE/warmup) — into `session`, stamped now, as a ready-to-adjust starting
    /// point ("use previous workout"). Returns the number of sets copied.
    @discardableResult
    public static func copyWorkout(from past: WorkoutSession,
                                   into session: WorkoutSession,
                                   in context: ModelContext) throws -> Int {
        let now = Date()
        var copied = 0
        for set in past.orderedSets where set.isOwnerSet {
            guard let ex = set.exercise else { continue }
            _ = try addSet(to: session, exercise: ex, weightKg: set.weight, reps: set.reps,
                           rpe: set.rpe, isWarmup: set.isWarmup, note: set.note,
                           completedAt: now, in: context)
            copied += 1
        }
        if session.title.isEmpty || session.title == "Workout" { session.title = past.title }
        session.plannedExerciseNames = []
        try context.save()
        return copied
    }

    // MARK: People / partners (field-testing §04)

    public static func allPeople(_ context: ModelContext) throws -> [Person] {
        try context.fetch(FetchDescriptor<Person>(sortBy: [SortDescriptor(\.name)]))
    }

    /// The owner Person, creating it on first use.
    @discardableResult
    public static func me(in context: ModelContext) throws -> Person {
        if let existing = try allPeople(context).first(where: { $0.isMe }) { return existing }
        let me = Person(name: "Me", isMe: true)
        context.insert(me)
        try context.save()
        return me
    }

    /// Finds a partner by case-insensitive name or creates one.
    @discardableResult
    public static func findOrCreatePerson(named name: String, in context: ModelContext) throws -> Person {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing = try allPeople(context).first(where: {
            $0.name.compare(trimmed, options: .caseInsensitive) == .orderedSame
        }) { return existing }
        let p = Person(name: trimmed, isMe: false)
        context.insert(p)
        try context.save()
        return p
    }

    /// Edits a logged set. Every parameter is "no change" when omitted, so editing
    /// weight/reps never clobbers `isWarmup`, the note, or RPE (history-edit bug
    /// fix). `performedBy` is double-optional: `nil` = leave attribution as-is,
    /// `.some(nil)` = re-attribute to the owner ("Me"), `.some(person)` = a partner.
    public static func updateSet(_ set: SetEntry,
                                 weightKg: Double? = nil,
                                 reps: Int? = nil,
                                 rpe: Double?? = nil,
                                 isWarmup: Bool? = nil,
                                 kind: SetKind? = nil,
                                 usesBodyweight: Bool? = nil,
                                 note: String?? = nil,
                                 exercise: Exercise? = nil,
                                 performedBy: Person?? = nil,
                                 barWeightKg: Double? = nil,
                                 in context: ModelContext) throws {
        if let weightKg { set.weight = weightKg }
        if let reps { set.reps = reps }
        if let rpe { set.rpe = rpe }
        if let isWarmup { set.isWarmup = isWarmup }
        if let kind { set.kind = kind }
        if let usesBodyweight { set.usesBodyweight = usesBodyweight }
        if let note { set.note = note }
        if let exercise { set.exercise = exercise }
        if let performedBy {
            // A "Me"/owner Person is normalized to nil so owner stats stay correct.
            set.performedBy = (performedBy?.isMe ?? true) ? nil : performedBy
        }
        if let barWeightKg {
            set.barWeightKg = barWeightKg
        }
        set.refreshCrossStoreReferences()
        set.updatedAt = Date()
        set.session?.updatedAt = Date()
        try context.save()
    }

    /// Reassigns every set of `oldExercise` in `session` to `newExercise` — the
    /// history-edit "I logged the wrong movement" fix. Owner AND partner sets
    /// move together, the planned-name list follows so the card header/prescription
    /// update, and duplicate planned names are de-duped. No-op (returns 0) when the
    /// exercise is unchanged. Returns the number of sets moved.
    @discardableResult
    public static func changeExercise(in session: WorkoutSession,
                                      from oldExercise: Exercise,
                                      to newExercise: Exercise,
                                      in context: ModelContext) throws -> Int {
        guard oldExercise.id != newExercise.id else { return 0 }
        let now = Date()
        let moved = (session.sets ?? []).filter { $0.exercise?.id == oldExercise.id }
        for s in moved {
            s.exercise = newExercise
            s.refreshCrossStoreReferences()
            s.updatedAt = now
        }
        var names = session.plannedExerciseNames
        if let idx = names.firstIndex(of: oldExercise.name) {
            names[idx] = newExercise.name
        }
        // Collapse any duplicate of the new name so we never render two cards.
        var seen = Set<String>()
        names = names.filter { seen.insert($0).inserted }
        session.plannedExerciseNames = names
        session.updatedAt = now
        try context.save()
        return moved.count
    }

    public static func deleteSet(_ set: SetEntry, keepExercisePlanned: Bool = false,
                                 in context: ModelContext) throws {
        let session = set.session
        let exerciseName = set.exercise?.name
        let exerciseID = set.exercise?.id
        let remainingForExercise = session?.orderedSets.filter {
            $0.id != set.id && $0.exercise?.id == exerciseID
        }.count ?? 1
        session?.updatedAt = Date()
        context.delete(set)
        if keepExercisePlanned, remainingForExercise == 0, let session, let exerciseName,
           !session.plannedExerciseNames.contains(where: {
               $0.compare(exerciseName, options: .caseInsensitive) == .orderedSame
           }) {
            session.plannedExerciseNames.append(exerciseName)
        }
        try context.save()
    }

    /// Phase E (field-test-fixes): resolves an entire exercise — all its sets
    /// and its planned name — from a session.
    @discardableResult
    public static func removeExercise(_ exercise: Exercise, from session: WorkoutSession,
                                       in context: ModelContext) throws -> Int {
        let sets = session.orderedSets.filter { $0.exercise?.id == exercise.id }
        for s in sets { context.delete(s) }
        session.plannedExerciseNames.removeAll {
            $0.compare(exercise.name, options: .caseInsensitive) == .orderedSame
        }
        session.updatedAt = Date()
        try context.save()
        return sets.count
    }

    /// Phase E (field-test-fixes): removes a planned exercise name from a
    /// session without touching any logged sets.
    public static func removePlannedExercise(named name: String, from session: WorkoutSession,
                                              in context: ModelContext) throws {
        session.plannedExerciseNames.removeAll {
            $0.compare(name, options: .caseInsensitive) == .orderedSame
        }
        session.updatedAt = Date()
        try context.save()
    }

    @discardableResult
    public static func reassignAndDeleteExercise(from custom: Exercise,
                                                  into builtIn: Exercise,
                                                  in context: ModelContext) throws -> Int {
        let moved = try reassignExerciseReferences(from: custom, into: builtIn, in: context)
        try context.save()
        return moved
    }

    public static func deleteSession(_ session: WorkoutSession, in context: ModelContext) throws {
        context.delete(session)
        try context.save()
    }

    public static func softDeleteSession(_ session: WorkoutSession, in context: ModelContext) throws {
        session.deletedAt = Date()
        try context.save()
    }

    public static func restoreSession(_ session: WorkoutSession, in context: ModelContext) throws {
        session.deletedAt = nil
        try context.save()
    }

    // MARK: Last-time & PRs (FR-1.3, FR-1.4, FR-5.2)

    /// Phase G (field-test-fixes): raw-weight, non-warmup set samples for an
    /// exercise by performer, newest first, excluding a session. Uses raw weight
    /// (effective load) for new-accounting sets.
    public static func performerSetHistory(for exercise: Exercise,
                                           performedBy person: Person?,
                                           excluding session: WorkoutSession?) -> [SetSample] {
        let sets = (exercise.sets ?? []).filter {
            $0.session?.id != session?.id && set($0, wasPerformedBy: person) && !$0.isWarmup
        }
        return sets
            .map { SetSample.from($0) }
            .sorted { $0.date > $1.date }
    }

    /// All non-warmup sets for an exercise as pure samples, newest first.
    /// Partner sets are excluded so they never affect the owner's stats
    /// (field-testing §04, decision #13). Uses effective load for calculations.
    public static func sampleHistory(for exercise: Exercise) -> [SetSample] {
        (exercise.sets ?? [])
            .filter { $0.isOwnerSet }
            .map { SetSample.from($0) }
            .sorted { $0.date > $1.date }
    }

    /// Adds a visible, ad-hoc movement to a live session without making it an
    /// explicit plan movement. Legacy sessions synthesize a prescription for every
    /// planned name from the session-wide ladder/load, so the existing projection
    /// is materialized first; only the original movements stay explicitly planned.
    @discardableResult
    public static func addAdHocExercise(_ exercise: Exercise,
                                        to session: WorkoutSession,
                                        in context: ModelContext) throws -> Bool {
        guard !session.plannedExerciseNames.contains(where: {
            $0.caseInsensitiveCompare(exercise.name) == .orderedSame
        }) else { return false }
        let explicitBeforeAdd = session.plannedPrescriptions
        if !explicitBeforeAdd.isEmpty {
            // Materialize a legacy synthesized plan while keeping every
            // planned/manual name that has no prescription row yet.
            session.setPlannedPrescriptionsPreservingExerciseNames(explicitBeforeAdd)
        }
        session.plannedExerciseNames.append(exercise.name)
        try context.save()
        return true
    }

    /// Whether a prospective set would be a new PR for the exercise.
    /// `weightKg` is the effective load (caller must compute before passing).
    public static func wouldBePR(exercise: Exercise,
                                 weightKg: Double,
                                 reps: Int,
                                 isWarmup: Bool,
                                 rule: PRRule,
                                 formula: OneRepMaxFormula,
                                 excluding session: WorkoutSession? = nil) -> Bool {
        let candidate = SetSample(weight: weightKg, reps: reps, isWarmup: isWarmup)
        let previous = (exercise.sets ?? [])
            .filter { (session == nil || $0.session?.id != session?.id) && $0.isOwnerSet }
            .map { SetSample.from($0) }
        return PRCalculator.isNewPR(candidate: candidate, previous: previous, rule: rule, formula: formula)
    }

    public struct RecentPR: Identifiable, Sendable {
        public var id: UUID
        public var exerciseName: String
        public var value: Double
        public var achievedAt: Date
        public var rule: PRRule
    }

    /// The best (PR) set per exercise, sorted by achievement date (FR-5.2).
    public static func recentPRs(_ context: ModelContext,
                                 rule: PRRule,
                                 formula: OneRepMaxFormula) throws -> [RecentPR] {
        let exercises = try allExercises(context)
        var prs: [RecentPR] = []
        for ex in exercises {
            let samples = sampleHistory(for: ex)
            guard let best = PRCalculator.bestSample(samples, rule: rule, formula: formula) else { continue }
            prs.append(RecentPR(id: ex.id, exerciseName: ex.name,
                                value: PRCalculator.metric(best, rule: rule, formula: formula),
                                achievedAt: best.date, rule: rule))
        }
        return prs.sorted { $0.achievedAt > $1.achievedAt }
    }

    // MARK: Trends (FR-5.1)

    /// Distinct training days (start-of-day) across all sessions (FR-5.4 heatmap).
    public static func trainingDays(_ context: ModelContext, calendar: Calendar = .current) throws -> Set<Date> {
        let sessions = try allSessions(context)
        return Set(sessions.map { calendar.startOfDay(for: $0.date) })
    }

    /// Flatten live sessions into pure `ExerciseSetSample`s for `PRTimeline`
    /// (FR-5.2). Only the owner's non-deleted, working sets are considered — the
    /// exact same filter the in-session PR badge uses (`isOwnerSet`), so the
    /// timeline can never claim a PR the badge wouldn't.
    public static func prSetSamples(from sessions: [WorkoutSession]) -> [ExerciseSetSample] {
        var out: [ExerciseSetSample] = []
        for session in sessions where session.deletedAt == nil {
            for set in session.orderedSets where set.isOwnerSet {
                guard let name = set.exercise?.name, !name.isEmpty else { continue }
                out.append(ExerciseSetSample(exerciseName: name, sample: SetSample.from(set)))
            }
        }
        return out
    }

    /// Every all-time PR event across the given sessions, ascending by date
    /// (FR-5.2). Thin bridge over `PRTimeline.events` for the Progress tab.
    public static func prEvents(from sessions: [WorkoutSession],
                                rule: PRRule,
                                formula: OneRepMaxFormula) -> [PREvent] {
        PRTimeline.events(sets: prSetSamples(from: sessions), rule: rule, formula: formula)
    }

    // MARK: Templates (FR-1.6)

    @discardableResult
    public static func createTemplate(name: String,
                                      exercises: [(name: String, sets: Int, reps: Int)],
                                      in context: ModelContext) throws -> SessionTemplate {
        let t = SessionTemplate(name: name)
        context.insert(t)
        for (i, e) in exercises.enumerated() {
            let te = TemplateExercise(exerciseName: e.name, order: i,
                                      targetSets: e.sets, targetReps: e.reps, template: t)
            context.insert(te)
        }
        try context.save()
        return t
    }

    public static func allTemplates(_ context: ModelContext) throws -> [SessionTemplate] {
        try context.fetch(FetchDescriptor<SessionTemplate>(sortBy: [SortDescriptor(\.name)]))
    }

    public static func deleteTemplate(_ t: SessionTemplate, in context: ModelContext) throws {
        context.delete(t)
        try context.save()
    }

    /// Starts a new empty session titled after a template, pre-resolving its
    /// exercises into the library (FR-1.6). Sets are still logged by the user.
    @discardableResult
    public static func startSession(from template: SessionTemplate,
                                    date: Date = Date(),
                                    in context: ModelContext) throws -> WorkoutSession {
        let session = WorkoutSession(title: template.name, date: date, templateName: template.name)
        context.insert(session)
        for te in template.orderedExercises {
            _ = try findOrCreateExercise(named: te.exerciseName, in: context)
        }
        try context.save()
        return session
    }

    /// Starts a session from a concrete `WorkoutPlan` (a strength preset,
    /// round4b §B-1). Pre-loads the prescribed movements as planned (ghost) cards
    /// and stamps `planKey` so the session view can render the scheme banner +
    /// per-item prescription.
    @discardableResult
    public static func startSession(from plan: WorkoutPlan,
                                    repLadder: [Int]? = nil,
                                    date: Date = Date(),
                                    isLogged: Bool = false,
                                    in context: ModelContext) throws -> WorkoutSession {
        let session = WorkoutSession(title: plan.displayTitle, date: date, isLogged: isLogged)
        session.planKey = plan.id
        session.plannedExerciseNames = plan.movementNames
        // A flexible template launched with a chosen rep scheme stamps the ladder
        // so the planned cards show "N sets · a-b-c" (feedback batch 3).
        if let repLadder, !repLadder.isEmpty { session.plannedRepLadder = repLadder }
        context.insert(session)
        for name in plan.movementNames {
            _ = try findOrCreateExercise(named: name, in: context)
        }
        try context.save()
        return session
    }

    /// Materializes a coaching `PrescribedSession` ("Do this workout", strength-pivot
    /// P5.3) into a fresh `WorkoutSession`: the prescribed movement(s) become planned
    /// (ghost) cards, the rep ladder seeds the pending set rows + default reps, and the
    /// prescribed load (if any) pre-fills the keypad. The session is otherwise an
    /// ordinary live strength session — the user logs the sets.
    @discardableResult
    public static func startSession(from prescribed: PrescribedSession,
                                    date: Date = Date(),
                                    in context: ModelContext) throws -> WorkoutSession {
        let session = WorkoutSession(title: prescribed.title, date: date)
        session.plannedExerciseNames = prescribed.exerciseNames
        if !prescribed.repLadder.isEmpty { session.plannedRepLadder = prescribed.repLadder }
        if let load = prescribed.loadKg, load > 0 { session.prescribedLoadKg = load }
        context.insert(session)
        for name in prescribed.exerciseNames {
            _ = try findOrCreateExercise(named: name, in: context)
        }
        try context.save()
        return session
    }

    /// Materializes a unified value-model session through the same runtime
    /// adapter used by Watch payloads. Existing `startSession` overloads remain
    /// compatibility paths for legacy presets and manual starts.
    @discardableResult
    public static func startSession(from planSession: Session,
                                    athlete: AthleteExecutionSnapshot,
                                    exerciseNameByKey: [String: String] = [:],
                                    date: Date = Date(),
                                    in context: ModelContext) throws -> WorkoutSession {
        let draft = try RuntimePrescriptionAdapter().materialize(
            planSession: planSession,
            exerciseNameByKey: exerciseNameByKey,
            athlete: athlete)
        let session = try createSession(title: draft.title, date: date, in: context)
        draft.apply(to: session)
        for name in draft.plannedExerciseNames {
            _ = try findOrCreateExercise(named: name, in: context)
        }
        try context.save()
        return session
    }

    // MARK: Cardio ingest (FR-2.1)

    /// Inserts ingested HealthKit workouts that aren't already present, keyed by
    /// HealthKit UUID. Ordered rules: (1) an exact UUID match never inserts and
    /// only fills missing data; (2) a Cladiron-recorded row with no HealthKit
    /// UUID and a narrow type/start/end match gets the UUID attached;
    /// (3) distinct third-party UUIDs are never time-matched to each other.
    /// Cladiron-authored and zero-duration workouts are skipped. Returns the
    /// number newly inserted.
    @discardableResult
    public static func ingest(_ workouts: [IngestedWorkout], in context: ModelContext) throws -> Int {
        let r = try ingestUnsaved(workouts, profile: nil, in: context)
        if r.inserted > 0 || r.enriched > 0 || r.matched > 0 { try context.save() }
        return r.inserted
    }

    /// Profile-aware HealthKit import (#422). Every inserted row gets the immutable
    /// profile snapshot and the accumulator summary; replays of a known UUID
    /// backfill missing/obsolete intensity once and never touch manual overrides.
    @discardableResult
    public static func ingest(_ workouts: [IngestedWorkout],
                              intensityProfile: CardioIntensityProfile,
                              in context: ModelContext) throws -> CardioImportReport {
        let r = try ingestUnsaved(workouts, profile: intensityProfile, in: context)
        if r.inserted > 0 || r.enriched > 0 || r.matched > 0 { try context.save() }
        return CardioImportReport(inserted: r.inserted, removed: 0,
                                  changed: r.enriched > 0 || r.matched > 0,
                                  enriched: r.enriched, unchanged: r.unchanged,
                                  rejected: r.rejected)
    }

    /// Idempotent backfill of HealthKit-imported rows lacking current intensity
    /// provenance. Skips manual overrides, recorded/logged/deleted/unknown rows,
    /// and rows with no duration. Returns the number of rows changed.
    @discardableResult
    public static func backfillImportedCardioIntensity(
        profile: CardioIntensityProfile, in context: ModelContext
    ) throws -> Int {
        let rows = try context.fetch(FetchDescriptor<CardioWorkout>())
        var count = 0
        for row in rows where row.deletedAt == nil
            && row.originValue == .healthKitImported
            && row.healthKitWorkoutUUID != nil {
            if applyIntensity(to: row, samples: row.orderedHRSamples.map { ($0.t, $0.bpm) },
                              profile: profile) { count += 1 }
        }
        if count > 0 { try context.save() }
        return count
    }

    /// Returns true only when the row actually changed.
    private static func applyIntensity(to row: CardioWorkout, samples: [(t: TimeInterval, bpm: Double)],
                                       profile: CardioIntensityProfile) -> Bool {
        guard row.duration > 0 else { return false }
        if row.intensitySummary != nil,
           row.cardioAlgorithmVersion == CardioIntensityPolicy.algorithmVersion { return false }
        let summary = CardioMinuteAccumulator.summarize(
            duration: max(0, row.duration),
            samples: samples.map { HRSamplePoint(t: $0.t, bpm: $0.bpm) }, profile: profile)
        // Keep a more complete existing profile; otherwise store the snapshot.
        if row.intensityProfile == nil {
            row.intensityProfile = profile
            row.effectiveRestingHR = profile.restingHR
            row.effectiveMaximumHR = profile.maximumHR
            row.heartRateMaximumSourceRaw = profile.maximumHRSource.rawValue
        }
        row.intensitySummary = summary
        row.cardioAlgorithmVersion = summary.algorithmVersion
        row.trainingZonePolicy = CardioIntensityPolicy.trainingZonePolicy
        row.updatedAt = Date()
        return true
    }

    /// Applies one anchored HealthKit delta in a single save: upserts first,
    /// then soft-deletes only rows imported from HealthKit whose UUID was
    /// deleted there. Cladiron-recorded rows are never removed by HealthKit.
    public static func applyCardioImport(upserts: [IngestedWorkout],
                                         deletedIDs: [UUID],
                                         intensityProfile: CardioIntensityProfile? = nil,
                                         in context: ModelContext) throws -> CardioImportReport {
        let r = try ingestUnsaved(upserts, profile: intensityProfile, in: context)
        var removed = 0
        if !deletedIDs.isEmpty {
            let ids = Set(deletedIDs)
            let rows = try context.fetch(FetchDescriptor<CardioWorkout>())
            let now = Date()
            for row in rows where row.deletedAt == nil && row.originValue == .healthKitImported {
                if let id = row.healthKitWorkoutUUID, ids.contains(id) {
                    row.deletedAt = now
                    removed += 1
                }
            }
        }
        var backfilled = 0
        if let intensityProfile {
            let rows = try context.fetch(FetchDescriptor<CardioWorkout>())
            for row in rows where row.deletedAt == nil && row.originValue == .healthKitImported
                && row.healthKitWorkoutUUID != nil {
                if applyIntensity(to: row, samples: row.orderedHRSamples.map { ($0.t, $0.bpm) },
                                  profile: intensityProfile) { backfilled += 1 }
            }
        }
        let changed = r.enriched > 0 || r.matched > 0 || backfilled > 0
        if r.inserted > 0 || changed || removed > 0 { try context.save() }
        return CardioImportReport(inserted: r.inserted, removed: removed, changed: changed,
                                  enriched: r.enriched + backfilled, unchanged: r.unchanged,
                                  rejected: r.rejected)
    }

    private static func ingestUnsaved(_ workouts: [IngestedWorkout],
                                      profile: CardioIntensityProfile?,
                                      in context: ModelContext)
        throws -> (inserted: Int, enriched: Int, matched: Int, unchanged: Int, rejected: Int) {
        var existing = try context.fetch(FetchDescriptor<CardioWorkout>())
        var inserted = 0, enriched = 0, matched = 0, unchanged = 0, rejected = 0
        for w in workouts {
            guard w.origin == .healthKitImported, w.end > w.start,
                  let kind = w.importedKind, !kind.isStrength else { rejected += 1; continue }
            if let match = existing.first(where: { $0.healthKitWorkoutUUID == w.id }) {
                var did = enrich(match, with: w, in: context)
                if let profile, match.originValue == .healthKitImported,
                   applyIntensity(to: match, samples: match.orderedHRSamples.map { ($0.t, $0.bpm) },
                                  profile: profile) { did = true }
                if did { enriched += 1 } else { unchanged += 1 }
                continue
            }
            if let match = existing.first(where: {
                $0.originValue == .cladironRecorded && $0.healthKitWorkoutUUID == nil &&
                $0.sourceValue == .watch && $0.typeValue == w.type &&
                abs($0.start.timeIntervalSince(w.start)) < 10 &&
                abs(($0.end ?? $0.start).timeIntervalSince(w.end)) < 10
            }) {
                match.healthKitWorkoutUUID = w.id
                matched += 1
                continue
            }
            // Imported from a file first, then seen in Health: one workout, not two.
            if let match = existing.first(where: {
                $0.healthKitWorkoutUUID == nil && $0.trackArchive != nil
                    && ActivityMatch.isSame(type: $0.typeValue, start: $0.start, end: $0.end ?? $0.start,
                                            otherType: w.type, otherStart: w.start, otherEnd: w.end)
            }) {
                match.healthKitWorkoutUUID = w.id
                matched += 1
                continue
            }
            let c = CardioWorkout(type: w.type, start: w.start, end: w.end,
                                   distance: w.distanceMeters, activeEnergy: w.activeEnergyKcal,
                                   avgHeartRate: w.avgHeartRate, maxHeartRate: w.maxHeartRate,
                                   source: w.source, healthKitWorkoutUUID: w.id,
                                   importedWorkoutKind: w.importedKind)
            let met = METEstimator.cardio(type: w.type, duration: w.end.timeIntervalSince(w.start))
            c.standardMETMinutes = met.metMinutes
            c.standardMETValue = met.standardMET
            c.metBasisRaw = met.basis.rawValue
            c.metMethodRaw = met.method.rawValue
            c.originValue = .healthKitImported
            c.healthKitProvenance = w.provenance
            context.insert(c)
            for p in w.hrSamples {
                context.insert(HRSample(t: p.t, bpm: p.bpm, cardio: c))
            }
            for route in w.routeSamples {
                context.insert(RouteSample(t: route.t, lat: route.lat, lon: route.lon,
                                           elevation: route.elevation, cardio: c))
            }
            if let profile {
                let summary = CardioMinuteAccumulator.summarize(
                    duration: max(0, w.end.timeIntervalSince(w.start)),
                    samples: w.hrSamples, profile: profile)
                c.intensityProfile = profile
                c.effectiveRestingHR = profile.restingHR
                c.effectiveMaximumHR = profile.maximumHR
                c.heartRateMaximumSourceRaw = profile.maximumHRSource.rawValue
                c.intensitySummary = summary
                c.cardioAlgorithmVersion = summary.algorithmVersion
                c.trainingZonePolicy = CardioIntensityPolicy.trainingZonePolicy
            }
            existing.append(c)
            inserted += 1
        }
        return (inserted, enriched, matched, unchanged, rejected)
    }

    /// Fills only missing fields on the row that already owns this UUID.
    /// Third-party provenance never replaces a Cladiron-recorded row's identity.
    private static func enrich(_ row: CardioWorkout, with w: IngestedWorkout,
                               in context: ModelContext) -> Bool {
        var changed = false
        if row.originValue == .healthKitImported, row.healthKitProvenance == nil, let p = w.provenance {
            row.healthKitProvenance = p; changed = true
        }
        if row.distance == nil, let d = w.distanceMeters { row.distance = d; changed = true }
        if row.activeEnergy == nil, let e = w.activeEnergyKcal { row.activeEnergy = e; changed = true }
        if row.avgHeartRate == nil, let a = w.avgHeartRate { row.avgHeartRate = a; changed = true }
        if row.maxHeartRate == nil, let m = w.maxHeartRate { row.maxHeartRate = m; changed = true }
        if row.orderedHRSamples.isEmpty, !w.hrSamples.isEmpty {
            for p in w.hrSamples { context.insert(HRSample(t: p.t, bpm: p.bpm, cardio: row)) }
            changed = true
        }
        if row.orderedRouteSamples.isEmpty, !w.routeSamples.isEmpty {
            for r in w.routeSamples {
                context.insert(RouteSample(t: r.t, lat: r.lat, lon: r.lon,
                                           elevation: r.elevation, cardio: row))
            }
            changed = true
        }
        return changed
    }

    /// Ingests the app-level Watch completion before HealthKit becomes
    /// available. Repeated envelopes are harmless, and a later HealthKit
    /// import is reconciled by workout identity (or matching watch timing).
    @discardableResult
    public static func ingest(_ completion: WatchCardioCompletion,
                              profile: CardioIntensityProfile? = nil,
                              in context: ModelContext) throws -> Bool {
        let all = try context.fetch(FetchDescriptor<CardioWorkout>())
        if all.contains(where: { $0.id == completion.id }) {
            return false
        }
        let summary = CardioWorkoutSummary(
            id: completion.id, type: completion.type, start: completion.start,
            end: completion.end, distanceMeters: completion.distanceMeters,
            hrSamples: completion.hrSamples,
            customTitle: completion.title,
            intensityProfile: profile,
            intensitySummary: profile.map { CardioMinuteAccumulator.summarize(
                duration: completion.movingSeconds,
                samples: completion.hrSamples, profile: $0) },
            metEstimate: METEstimator.cardio(type: completion.type,
                                              duration: completion.movingSeconds),
            detail: completion.detail)
        let saved = try saveRecordedCardio(summary, source: .watch,
                                    healthKitWorkoutUUID: nil, in: context)
        if completion.type == .swim {
            saved.laps = completion.swimmingLapCount
            if let length = completion.poolLengthMeters, length.isFinite, length > 0 {
                saved.notes = {
                    #if os(Linux)
                    "Lap Pool · \(length.formatted()) m per lap"
                    #else
                    String(localized: "Lap Pool · \(length.formatted()) m per lap", bundle: .module)
                    #endif
                }()
            }
            try context.save()
        }
        // Aggregate values include every HR reading rendered during the run,
        // including polling values that race a builder callback.
        if let average = completion.avgHeartRate { saved.avgHeartRate = average }
        if let maximum = completion.maxHeartRate { saved.maxHeartRate = maximum }
        if completion.avgHeartRate != nil || completion.maxHeartRate != nil {
            try context.save()
        }
        return true
    }

    /// One activity as backups and activity files carry it.
    public static func exportRow(_ c: CardioWorkout) -> ExportCardio {
        ExportCardio(
            id: c.id, type: c.type, start: c.start, end: c.end,
            distanceMeters: c.distance, activeEnergyKcal: c.activeEnergy,
            avgHeartRate: c.avgHeartRate, source: c.source,
            maxHeartRate: c.maxHeartRate, laps: c.laps, targetLaps: c.targetLaps,
            targetDistance: c.targetDistance, notes: c.notes, isLogged: c.isLogged,
            customTitle: c.customTitle, importedWorkoutKindRaw: c.importedWorkoutKindRaw,
            recordOriginRaw: c.recordOriginRaw,
            healthKitProvenanceData: c.healthKitProvenanceData.isEmpty ? nil : c.healthKitProvenanceData,
            intervalDetailData: c.intervalDetailData.isEmpty ? nil : c.intervalDetailData,
            cardioAlgorithmVersionRaw: c.cardioAlgorithmVersionRaw,
            effectiveRestingHR: c.effectiveRestingHR,
            effectiveMaximumHR: c.effectiveMaximumHR,
            heartRateMaximumSourceRaw: c.heartRateMaximumSourceRaw,
            trainingZonePolicyRaw: c.trainingZonePolicyRaw,
            intensitySummaryData: c.intensitySummaryData.isEmpty ? nil : c.intensitySummaryData,
            intensityProfileData: c.intensityProfileData.isEmpty ? nil : c.intensityProfileData,
            standardMETMinutes: c.standardMETMinutes, standardMETValue: c.standardMETValue,
            metBasisRaw: c.metBasisRaw, metMethodRaw: c.metMethodRaw,
            activityDetailData: c.activityDetailData.isEmpty ? nil : c.activityDetailData,
            hrSamples: c.heartRatePoints.map { ExportHRSample(t: $0.t, bpm: $0.bpm) },
            routeSamples: c.routeFixes.map {
                ExportRouteSample(t: $0.t, lat: $0.lat, lon: $0.lon, elevation: $0.elevation)
            })
    }

    public static func allCardio(_ context: ModelContext) throws -> [CardioWorkout] {
        try context.fetch(FetchDescriptor<CardioWorkout>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.start, order: .reverse)]
        ))
    }

    /// See `sessions(since:in:)` — same rationale, for cardio.
    public static func cardio(since date: Date, in context: ModelContext) throws -> [CardioWorkout] {
        try context.fetch(FetchDescriptor<CardioWorkout>(
            predicate: #Predicate { $0.deletedAt == nil && $0.start >= date },
            sortBy: [SortDescriptor(\.start, order: .reverse)]
        ))
    }

    /// One-time migration: backfill `importedWorkoutKind` for existing .other
    /// CardioWorkout rows that were imported before the recovery-aware redesign.
    /// Without original HKWorkoutActivityType metadata, cannot backfill with
    /// certainty — retains nil (unknown).
    public static func backfillImportedWorkoutKinds(in context: ModelContext) throws {
        let all = try allCardio(context)
        for c in all where c.typeValue == .other && c.importedWorkoutKind == nil {
            _ = c
        }
    }

    /// Persists a workout recorded on the iPhone (FR-2.2–2.5) into the local
    /// store, computing avg/max HR and attaching HR + route samples. The
    /// `healthKitWorkoutUUID` links to the HK copy so re-ingest won't duplicate.
    @discardableResult
    public static func saveRecordedCardio(_ summary: CardioWorkoutSummary,
                                          source: CardioSource,
                                          healthKitWorkoutUUID: UUID?,
                                          in context: ModelContext) throws -> CardioWorkout {
        let bpms = summary.hrSamples.map(\.bpm).filter { $0 > 0 }
        let avg = bpms.isEmpty ? nil : bpms.reduce(0, +) / Double(bpms.count)
        let maxHR = bpms.max()
        let c = CardioWorkout(id: summary.id, type: summary.type, start: summary.start,
                              end: summary.end, distance: summary.distanceMeters,
                              activeEnergy: summary.activeEnergyKcal, avgHeartRate: avg,
                              maxHeartRate: maxHR,
                              targetDistance: summary.targetDistanceMeters, source: source,
                              healthKitWorkoutUUID: healthKitWorkoutUUID,
                              isLogged: summary.isLogged, customTitle: summary.customTitle)
        c.intervalSummary = summary.intervalSummary
        var detail = summary.detail ?? CardioActivityDetail()
        if summary.route.count > 1 {
            detail.bestEfforts = CardioRouteStore.bestEfforts(type: summary.type, route: summary.route,
                                                              pauses: detail.pauses,
                                                              distance: summary.distanceMeters)
        }
        c.activityDetail = detail
        if let profile = summary.intensityProfile {
            c.intensityProfile = profile
            c.effectiveRestingHR = profile.restingHR
            c.effectiveMaximumHR = profile.maximumHR
            c.heartRateMaximumSourceRaw = profile.maximumHRSource.rawValue
        }
        if let intensity = summary.intensitySummary ?? summary.intensityProfile.map({ profile in
            CardioMinuteAccumulator.summarize(duration: summary.movingSeconds,
                                               samples: summary.movingHRSamples,
                                               profile: profile)
        }) {
            c.intensitySummary = intensity
            c.cardioAlgorithmVersion = intensity.algorithmVersion
            c.trainingZonePolicy = CardioIntensityPolicy.trainingZonePolicy
        }
        if let met = summary.metEstimate {
            c.standardMETMinutes = met.metMinutes
            c.standardMETValue = met.standardMET
            c.metBasisRaw = met.basis.rawValue
            c.metMethodRaw = met.method.rawValue
        }
        context.insert(c)
        for p in summary.hrSamples { context.insert(HRSample(t: p.t, bpm: p.bpm, cardio: c)) }
        for f in summary.route {
            context.insert(RouteSample(t: f.t, lat: f.lat, lon: f.lon, elevation: f.elevation, cardio: c))
        }
        try context.save()
        return c
    }

    /// Persists a **manually logged** cardio/interval workout (feedback batch 6
    /// item 3): the same shape as a recorded one — so it appears identically in
    /// history — but flagged `isLogged`, with no live HR or GPS route. `customTitle`
    /// carries an "Other Cardio" free-text label (e.g. "Rowing").
    @discardableResult
    public static func saveLoggedCardio(type: CardioType, start: Date,
                                        durationSeconds: TimeInterval,
                                        distanceMeters: Double? = nil,
                                        customTitle: String? = nil,
                                        intervalSummary: IntervalSummary? = nil,
                                        in context: ModelContext) throws -> CardioWorkout {
        let trimmed = customTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = CardioWorkoutSummary(
            id: UUID(), type: type, start: start,
            end: start.addingTimeInterval(max(0, durationSeconds)),
            distanceMeters: distanceMeters,
            intervalSummary: intervalSummary,
            customTitle: (trimmed?.isEmpty == false) ? trimmed : nil,
            isLogged: true)
        return try saveRecordedCardio(summary, source: .iphone,
                                      healthKitWorkoutUUID: nil, in: context)
    }

    /// Persists a pool swim (round4b feedback #3): time + lap count only, no
    /// distance/calorie estimate. `targetLaps` is the goal the user set, `laps`
    /// what they completed.
    @discardableResult
    public static func saveSwim(id: UUID = UUID(), start: Date, end: Date, laps: Int, targetLaps: Int?,
                                healthKitWorkoutUUID: UUID? = nil,
                                intensityProfile: CardioIntensityProfile? = nil,
                                intensitySummary: CardioMinuteSummary? = nil,
                                metEstimate: METEstimate? = nil,
                                in context: ModelContext) throws -> CardioWorkout {
        let c = CardioWorkout(id: id, type: .swim, start: start, end: end,
                               laps: laps, targetLaps: targetLaps, source: .iphone)
        c.healthKitWorkoutUUID = healthKitWorkoutUUID
        if let profile = intensityProfile {
            c.intensityProfile = profile
            c.effectiveRestingHR = profile.restingHR
            c.effectiveMaximumHR = profile.maximumHR
            c.heartRateMaximumSourceRaw = profile.maximumHRSource.rawValue
        }
        if let intensitySummary {
            c.intensitySummary = intensitySummary
            c.cardioAlgorithmVersion = intensitySummary.algorithmVersion
            c.trainingZonePolicy = CardioIntensityPolicy.trainingZonePolicy
        }
        if let metEstimate {
            c.standardMETMinutes = metEstimate.metMinutes
            c.standardMETValue = metEstimate.standardMET
            c.metBasisRaw = metEstimate.basis.rawValue
            c.metMethodRaw = metEstimate.method.rawValue
        }
        context.insert(c)
        try context.save()
        return c
    }

    public static func deleteCardio(_ c: CardioWorkout, in context: ModelContext) throws {
        context.delete(c)
        try context.save()
    }

    public static func softDeleteCardio(_ c: CardioWorkout, in context: ModelContext) throws {
        c.deletedAt = Date()
        try context.save()
    }

    public static func restoreCardio(_ c: CardioWorkout, in context: ModelContext) throws {
        c.deletedAt = nil
        try context.save()
    }

    // MARK: Export / Import (FR-6)

    public static func buildExport(_ context: ModelContext,
                                     coachPreferences: ExportCoachPreferences? = nil,
                                     preferences: ExportPreferences? = nil) throws -> CadenceExport {
        let sessions = try allSessions(context).map { session -> ExportSession in
            let sets = session.orderedSets.map { set in
                ExportSet(id: set.id,
                          exerciseName: set.exercise?.name ?? "",
                          category: set.exercise?.category,
                          weightKg: set.weight, reps: set.reps, order: set.order,
                          isWarmup: set.isWarmup, rpe: set.rpe, note: set.note,
                          completedAt: set.completedAt,
                          performedBy: set.isOwnerSet ? nil : set.performedBy?.name,
                          barWeightKg: set.loadAccountingMode != nil ? set.barWeightKg : nil,
                          loadMultiplier: set.loadAccountingMode != nil ? set.loadMultiplier : nil,
                          loadAccountingMode: set.loadAccountingMode,
                          usesBodyweight: set.usesBodyweight,
                          kind: set.kind == .working || set.kind == .warmup
                              ? nil : set.kind.rawValue)
            }
            return ExportSession(
                id: session.id, title: session.title, date: session.date,
                notes: session.notes, sets: sets,
                endedAt: session.endedAt, isLogged: session.isLogged,
                planKey: session.planKey, templateName: session.templateName,
                plannedExerciseNames: session.plannedExerciseNames.isEmpty ? nil : session.plannedExerciseNames,
                plannedRepLadder: session.plannedRepLadder.isEmpty ? nil : session.plannedRepLadder,
                warmupSeconds: session.warmupSeconds, cooldownSeconds: session.cooldownSeconds,
                prescribedLoadKg: session.prescribedLoadKg,
                activePartnerIDs: session.activePartnerIDs.isEmpty ? nil : session.activePartnerIDs,
                plannedPrescriptions: session.plannedPrescriptions.isEmpty ? nil : session.plannedPrescriptions,
                plannedPerformerPrescriptions: session.plannedPerformerPrescriptions.isEmpty
                    ? nil : session.plannedPerformerPrescriptions,
                planSessionID: session.planSessionID,
                lastMeaningfulActivityAt: session.lastMeaningfulActivityAt,
                inactivityAutoEndedAt: session.inactivityAutoEndedAt,
                endReasonRaw: session.endReasonRaw)
        }
        let cardio = try allCardio(context).map(exportRow)
        let assessments = try context.fetch(FetchDescriptor<Assessment>()).map { a in
            ExportAssessment(id: a.id, date: a.date, kind: a.kind, value: a.value,
                             inputWeight: a.inputWeight, inputReps: a.inputReps,
                             exerciseName: a.exerciseName, protocolName: a.protocolName, notes: a.notes,
                             inputDistance: a.inputDistance, inputTime: a.inputTime,
                             inputEndingHR: a.inputEndingHR, inputAge: a.inputAge, inputSex: a.inputSex)
        }
        let allEx = try allExercises(context)
        let customExercises: [ExportExercise] = allEx
            .filter { $0.isCustom }
            .map { ex in
                ExportExercise(
                    id: ex.id,
                    name: ex.name,
                    category: ex.category,
                    primaryMuscles: ex.primaryMuscles,
                    secondaryMuscles: ex.secondaryMuscles,
                    equipment: ex.equipment,
                    isLateral: ex.isLateral,
                    mechanics: ex.mechanics,
                    force: ex.force,
                    level: ex.level,
                    instructions: ex.instructions,
                    defaultBarWeightKg: ex.defaultBarWeightKg,
                    loadAccountingMode: ex.loadAccountingMode,
                    directMuscles: ex.directMuscles.map(\.rawValue),
                    indirectMuscles: ex.indirectMuscles.map(\.rawValue),
                    stabilizerMuscles: ex.stabilizerMuscles.map(\.rawValue),
                    trainingTypes: ex.trainingTypes.map(\.rawValue),
                    modalities: ex.modalities.map(\.rawValue),
                    sportContexts: ex.sportContexts.map(\.rawValue),
                    movementPatternIDs: ex.movementPatternIDs,
                    volumeEligible: ex.volumeEligible,
                    annotationConfidence: ex.annotationConfidence,
                    sourceExerciseID: ex.sourceExerciseID,
                    customPhotoData: ex.customPhotoData.isEmpty ? nil : ex.customPhotoData)
            }
        let suggestionExclusions = try context.fetch(FetchDescriptor<ExerciseSuggestionExclusion>(
            predicate: #Predicate { $0.isActive },
            sortBy: [SortDescriptor(\ExerciseSuggestionExclusion.exerciseNameSnapshot)]))
            .map {
                ExportSuggestionExclusion(exerciseKey: $0.exerciseKey,
                                          exerciseName: $0.exerciseNameSnapshot,
                                          reasonRaw: $0.reasonRaw)
            }
        return CadenceExport(sessions: sessions, cardio: cardio, assessments: assessments,
                             exercises: customExercises,
                             suggestionExclusions: suggestionExclusions,
                             coachPreferences: coachPreferences, preferences: preferences,
                             nativeDatabase: try NativeDatabaseExport.build(from: context))
    }

    /// Applies parsed sessions (from the Gmail importer) into the store,
    /// creating exercises as needed (UC-7). Returns sessions created.
    @discardableResult
    public static func apply(_ parsed: [ParsedSession], in context: ModelContext) throws -> Int {
        for ps in parsed {
            let session = WorkoutSession(title: ps.title, date: ps.date ?? Date())
            context.insert(session)
            var order = 0
            for pe in ps.exercises {
                let ex = try findOrCreateExercise(named: pe.name, category: pe.category, in: context)
                for set in pe.sets {
                    let s = SetEntry(weight: set.weightKg, reps: set.reps, order: order,
                                     completedAt: ps.date ?? Date(), session: session, exercise: ex)
                    context.insert(s)
                    order += 1
                }
            }
        }
        try context.save()
        return parsed.count
    }

    /// Merges a JSON export back into the store, skipping rows whose id already
    /// exists (FR-6.2 import). Returns the number of sessions + cardio + assessments
    /// added. Preferences (`export.preferences` / `export.coachPreferences`) are
    /// applied by the app layer, which owns UserDefaults.
    @discardableResult
    public static func merge(_ export: CadenceExport, in context: ModelContext) throws -> Int {
        var added = 0

        // Case-folded exercise + person caches, built once, so import is O(sets)
        // instead of O(sets × exercises) (a full `allExercises` fetch per set).
        var exerciseByName: [String: Exercise] = [:]
        // Pre-load custom exercises from export (v5+)
        for exportEx in export.exercises {
            let key = ExerciseLibrary.lookupKey(exportEx.name)
            if exerciseByName[key] != nil { continue }
            if exportEx.primaryMuscles.isEmpty,
               let template = ExerciseLibrary.template(matching: exportEx.name) {
                var allLocal = try allExercises(context)
                let builtIn = try ensureBuiltInExercise(from: template, in: context, allExercises: &allLocal)
                exerciseByName[key] = builtIn
                exerciseByName[ExerciseLibrary.lookupKey(template.name)] = builtIn
                continue
            }
            let allLocal = try allExercises(context)
            if allLocal.contains(where: { $0.id == exportEx.id || ExerciseLibrary.lookupKey($0.name) == key }) { continue }
            let ex = Exercise(
                id: exportEx.id,
                name: exportEx.name,
                category: exportEx.category.flatMap(ExerciseCategory.init(rawValue:)),
                isCustom: true,
                equipment: exportEx.equipment.flatMap(Equipment.init(rawValue:)),
                isLateral: exportEx.isLateral,
                mechanics: exportEx.mechanics.flatMap(Mechanics.init(rawValue:)),
                force: exportEx.force.flatMap(Force.init(rawValue:)),
                primaryMuscles: MuscleGroup.canonicalize(exportEx.primaryMuscles).map(\.rawValue),
                secondaryMuscles: MuscleGroup.canonicalize(exportEx.secondaryMuscles).map(\.rawValue),
                instructions: exportEx.instructions,
                customPhotoData1: exportEx.customPhotoData?.first,
                customPhotoData2: exportEx.customPhotoData?.dropFirst().first,
                level: exportEx.level,
                loadAccountingMode: exportEx.loadAccountingMode.flatMap(LoadAccountingMode.init(rawValue:)),
                defaultBarWeightKg: exportEx.defaultBarWeightKg,
                directMuscles: MuscleGroup.canonicalize(exportEx.directMuscles ?? []),
                indirectMuscles: MuscleGroup.canonicalize(exportEx.indirectMuscles ?? []),
                stabilizerMuscles: MuscleGroup.canonicalize(exportEx.stabilizerMuscles ?? []),
                trainingTypes: ExerciseTrainingType.decode(exportEx.trainingTypes ?? []),
                modalities: ExerciseModality.decode(exportEx.modalities ?? []),
                sportContexts: ExerciseSportContext.decode(exportEx.sportContexts ?? []),
                movementPatternIDs: exportEx.movementPatternIDs ?? [],
                volumeEligible: exportEx.volumeEligible ?? true,
                annotationConfidence: exportEx.annotationConfidence
                    .flatMap(AnnotationConfidence.init(rawValue:)),
                sourceExerciseID: exportEx.sourceExerciseID)
            context.insert(ex)
            exerciseByName[key] = ex
        }
        for ex in try allExercises(context) { exerciseByName[ExerciseLibrary.lookupKey(ex.name)] = ex }
        var personByName: [String: Person] = [:]
        for p in try allPeople(context) { personByName[ExerciseLibrary.lookupKey(p.name)] = p }

        func resolveExercise(named name: String, category: ExerciseCategory?) throws -> Exercise {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = ExerciseLibrary.lookupKey(trimmed)
            let template = ExerciseLibrary.template(matching: trimmed)
            if let hit = exerciseByName[key] {
                if hit.isCustom, hit.primaryMuscles.isEmpty, let template {
                    var allLocal = try allExercises(context)
                    let builtIn = try ensureBuiltInExercise(from: template, in: context, allExercises: &allLocal)
                    _ = try reassignExerciseReferences(from: hit, into: builtIn, in: context)
                    exerciseByName[key] = builtIn
                    exerciseByName[ExerciseLibrary.lookupKey(template.name)] = builtIn
                    return builtIn
                }
                return hit
            }
            if let template,
               let hit = exerciseByName[ExerciseLibrary.lookupKey(template.name)] {
                exerciseByName[key] = hit
                return hit
            }
            if let template {
                var allLocal = try allExercises(context)
                let builtIn = try ensureBuiltInExercise(from: template, in: context, allExercises: &allLocal)
                exerciseByName[key] = builtIn
                exerciseByName[ExerciseLibrary.lookupKey(template.name)] = builtIn
                return builtIn
            }
            let resolvedCategory = category
            let keywords = ExerciseSearch.keywords(
                name: trimmed, equipment: nil, isLateral: false,
                force: nil, mechanics: nil,
                primaryMuscles: [], secondaryMuscles: [],
                category: resolvedCategory)
            let ex = Exercise(name: trimmed, category: resolvedCategory,
                              muscleGroups: [], isCustom: true, searchKeywords: keywords)
            context.insert(ex)
            exerciseByName[key] = ex
            return ex
        }

        func resolvePerson(named name: String) -> Person {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = ExerciseLibrary.lookupKey(trimmed)
            if let hit = personByName[key] { return hit }
            let p = Person(name: trimmed, isMe: false)
            context.insert(p)
            personByName[key] = p
            return p
        }

        func canonicalPlannedExerciseNames(_ names: [String]) -> [String] {
            var seen = Set<String>()
            var result: [String] = []
            for name in names {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                let resolved = ExerciseLibrary.template(matching: trimmed)?.name ?? trimmed
                guard seen.insert(ExerciseLibrary.lookupKey(resolved)).inserted else { continue }
                result.append(resolved)
            }
            return result
        }

        // Batch saves to bound peak memory on large imports (year-plus of HR/route
        // samples). Save every ~25 cardio workouts / ~50k sample inserts.
        var pendingSamples = 0
        func maybeSave(force: Bool = false) throws {
            if force || pendingSamples >= 50_000 {
                try context.save()
                pendingSamples = 0
            }
        }

        // Sessions. Dedup IDs via a lightweight id-only fetch (no full model faults).
        var sessionDesc = FetchDescriptor<WorkoutSession>()
        sessionDesc.propertiesToFetch = [\.id]
        let existingSessionIDs = Set(try context.fetch(sessionDesc).map(\.id))
        for es in export.sessions where !existingSessionIDs.contains(es.id) {
            let session = WorkoutSession(id: es.id, title: es.title, date: es.date, notes: es.notes)
            session.endedAt = es.endedAt
            session.isLogged = es.isLogged ?? false
            session.templateName = es.templateName
            session.planKey = es.planKey
            if let names = es.plannedExerciseNames { session.plannedExerciseNames = canonicalPlannedExerciseNames(names) }
            if let ladder = es.plannedRepLadder { session.plannedRepLadder = ladder }
            if let prescriptions = es.plannedPrescriptions { session.plannedPrescriptions = prescriptions }
            if let performerPlans = es.plannedPerformerPrescriptions {
                session.plannedPerformerPrescriptions = performerPlans
            }
            session.planSessionID = es.planSessionID
            session.warmupSeconds = es.warmupSeconds ?? 0
            session.cooldownSeconds = es.cooldownSeconds ?? 0
            session.lastMeaningfulActivityAt = es.lastMeaningfulActivityAt
            session.inactivityAutoEndedAt = es.inactivityAutoEndedAt
            session.endReasonRaw = es.endReasonRaw
            session.prescribedLoadKg = es.prescribedLoadKg ?? 0
            if let partners = es.activePartnerIDs { session.activePartnerIDs = partners }
            context.insert(session)
            for set in es.sets {
                let cat = set.category.flatMap(ExerciseCategory.init(rawValue:))
                let ex = try resolveExercise(named: set.exerciseName, category: cat)
                let person = set.performedBy.map { resolvePerson(named: $0) }
                let s = SetEntry(id: set.id, weight: set.weightKg, reps: set.reps, order: set.order,
                                 isWarmup: set.isWarmup, usesBodyweight: set.usesBodyweight ?? false,
                                 rpe: set.rpe, note: set.note,
                                 completedAt: set.completedAt, session: session, exercise: ex,
                                 performedBy: person,
                                 barWeightKg: set.barWeightKg ?? 0,
                                 loadMultiplier: set.loadMultiplier ?? 1.0,
                                 loadAccountingMode: set.loadAccountingMode,
                                 kind: set.kind.flatMap(SetKind.init(rawValue:)) ?? .working)
                context.insert(s)
                pendingSamples += 1
            }
            added += 1
            try maybeSave()
        }

        // Cardio (was previously dropped on import — the big data-loss bug)
        var cardioDesc = FetchDescriptor<CardioWorkout>()
        cardioDesc.propertiesToFetch = [\.id]
        let existingCardioIDs = Set(try context.fetch(cardioDesc).map(\.id))
        var cardioSinceSave = 0
        for ec in export.cardio where !existingCardioIDs.contains(ec.id) {
            let type = CardioType(rawValue: ec.type) ?? .other
            let source = CardioSource(rawValue: ec.source) ?? .iphone
            let kind = ec.importedWorkoutKindRaw.flatMap(ImportedWorkoutKind.init(rawValue:))
            let cardio = CardioWorkout(id: ec.id, type: type, start: ec.start, end: ec.end,
                                       distance: ec.distanceMeters, activeEnergy: ec.activeEnergyKcal,
                                       avgHeartRate: ec.avgHeartRate, maxHeartRate: ec.maxHeartRate,
                                       laps: ec.laps, targetLaps: ec.targetLaps,
                                       targetDistance: ec.targetDistance, source: source,
                                       notes: ec.notes, isLogged: ec.isLogged ?? false,
                                       customTitle: ec.customTitle, importedWorkoutKind: kind)
            cardio.recordOriginRaw = ec.recordOriginRaw
            cardio.healthKitProvenanceData = ec.healthKitProvenanceData ?? ""
            cardio.intervalDetailData = ec.intervalDetailData ?? ""
            cardio.cardioAlgorithmVersionRaw = ec.cardioAlgorithmVersionRaw
            cardio.effectiveRestingHR = ec.effectiveRestingHR
            cardio.effectiveMaximumHR = ec.effectiveMaximumHR
            cardio.heartRateMaximumSourceRaw = ec.heartRateMaximumSourceRaw
            cardio.trainingZonePolicyRaw = ec.trainingZonePolicyRaw
            cardio.intensitySummaryData = ec.intensitySummaryData ?? ""
            cardio.intensityProfileData = ec.intensityProfileData ?? ""
            cardio.standardMETMinutes = ec.standardMETMinutes
            cardio.standardMETValue = ec.standardMETValue
            cardio.metBasisRaw = ec.metBasisRaw
            cardio.metMethodRaw = ec.metMethodRaw
            cardio.activityDetailData = ec.activityDetailData ?? ""
            context.insert(cardio)
            if cardio.activityDetail.importSource != nil {
                cardio.trackArchive = ActivityTrackArchive(ec).encoded()
                added += 1
                cardioSinceSave += 1
                if cardioSinceSave >= 25 { try maybeSave(force: true); cardioSinceSave = 0 }
                continue
            }
            for hr in ec.hrSamples ?? [] {
                context.insert(HRSample(t: hr.t, bpm: hr.bpm, cardio: cardio))
                pendingSamples += 1
            }
            for r in ec.routeSamples ?? [] {
                context.insert(RouteSample(t: r.t, lat: r.lat, lon: r.lon, elevation: r.elevation, cardio: cardio))
                pendingSamples += 1
            }
            added += 1
            cardioSinceSave += 1
            if cardioSinceSave >= 25 { try maybeSave(force: true); cardioSinceSave = 0 }
            else { try maybeSave() }
        }

        // Assessments (were never exported/imported before)
        var assessmentDesc = FetchDescriptor<Assessment>()
        assessmentDesc.propertiesToFetch = [\.id]
        let existingAssessmentIDs = Set(try context.fetch(assessmentDesc).map(\.id))
        for ea in export.assessments where !existingAssessmentIDs.contains(ea.id) {
            let kind = AssessmentKind(rawValue: ea.kind) ?? .pushupMax
            let a = Assessment(id: ea.id, date: ea.date, kind: kind, value: ea.value,
                               inputWeight: ea.inputWeight ?? 0, inputReps: ea.inputReps ?? 0,
                               exerciseName: ea.exerciseName, protocolName: ea.protocolName, notes: ea.notes,
                               inputDistance: ea.inputDistance, inputTime: ea.inputTime,
                               inputEndingHR: ea.inputEndingHR, inputAge: ea.inputAge, inputSex: ea.inputSex)
            context.insert(a)
            added += 1
        }

        // Personal suggestion preferences are separate from catalog data and
        // round-trip through backup/restore without affecting workout counts.
        for ee in export.suggestionExclusions {
            let existing = try context.fetch(FetchDescriptor<ExerciseSuggestionExclusion>(
                predicate: #Predicate { $0.exerciseKey == ee.exerciseKey })).first
            let reason = ExerciseSuggestionExclusionReason(rawValue: ee.reasonRaw)
                ?? .personalPreference
            if let existing {
                existing.exerciseNameSnapshot = ee.exerciseName
                existing.reason = reason
                existing.isActive = true
                existing.updatedAt = Date()
            } else {
                context.insert(ExerciseSuggestionExclusion(
                    exerciseKey: ee.exerciseKey,
                    exerciseNameSnapshot: ee.exerciseName,
                    reason: reason,
                    originDevice: "import"))
            }
        }

        if let nativeDatabase = export.nativeDatabase {
            // Preserve the historical return contract: callers use `added` as
            // the user-facing count of sessions/cardio/assessments, while the
            // native archive restores supporting rows (people, exercises,
            // samples, templates, plans, and settings) without inflating that
            // summary.
            _ = try NativeDatabaseExport.merge(nativeDatabase, in: context)
        }
        try context.save()
        return added
    }
}
#endif
