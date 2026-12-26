import Foundation

/// A pure, formatting-free value describing a finished workout, built from
/// either a strength `WorkoutSession` or a `CardioWorkout` (field-testing
/// Round 4 A3). The view layer owns all `String` formatting (`Format.*`,
/// `CardioMath.formatPace`); this type only carries raw typed fields so it is
/// `swift test`-able and never leaks `@Model` rows.
///
/// For a strength session the cardio fields (`distanceM`, `paceSecPerKm`,
/// `calories`, `avgHR`, `maxHR`, `hr`, `route`) are nil/empty; for a cardio
/// workout the strength fields (`totalVolumeKg`, `exercises`) are nil/empty.
public struct WorkoutSummaryData: Equatable, Sendable {
    public enum Kind: String, Sendable { case strength, cardio }

    /// One logged working set, in logged order (field test 2026-08-18 #1).
    public struct SetLine: Equatable, Sendable {
        /// Canonical kg. For a bodyweight set this is the *added* load (0 = pure BW).
        public let weightKg: Double
        public let reps: Int
        public let usesBodyweight: Bool

        public init(weightKg: Double, reps: Int, usesBodyweight: Bool) {
            self.weightKg = weightKg
            self.reps = reps
            self.usesBodyweight = usesBodyweight
        }
    }

    /// One performer's working sets for an exercise. `isMe` sorts first and is
    /// labelled "Me"; partners follow in first-appearance order.
    public struct PerformerLine: Equatable, Sendable, Identifiable {
        public let name: String
        public let isMe: Bool
        public let sets: [SetLine]
        public var id: String { name }

        public init(name: String, isMe: Bool, sets: [SetLine]) {
            self.name = name
            self.isMe = isMe
            self.sets = sets
        }
    }

    /// One exercise's roll-up within a strength summary. Reflects the **owner's
    /// working (non-warmup) sets only** — partner and warmup sets are excluded
    /// (field-testing §04, decision #13), matching `WorkoutSession.totalVolume`.
    public struct ExerciseLine: Equatable, Sendable {
        public let sourceExerciseID: UUID?
        public let name: String
        public let setCount: Int
        /// Heaviest working-set weight (kg) for this exercise, if any. For a
        /// bodyweight exercise this is the heaviest *added* load (0 = pure BW).
        public let topSetWeightKg: Double?
        /// Reps of each working set, in logged order.
        public let reps: [Int]
        /// True when this exercise's working sets are bodyweight (feedback batch
        /// 3) — the view renders "BW" / "BW + X" rather than a bare weight.
        public let usesBodyweight: Bool
        /// Every performer's working sets for this exercise — "Me" first, then
        /// each partner in first-appearance order. Populated for the owner's
        /// lines so the summary can expand read-only detail without entering the
        /// editor (field test 2026-08-18 #1); empty on a partner roll-up line.
        public let performers: [PerformerLine]

        public init(name: String, setCount: Int, topSetWeightKg: Double?, reps: [Int],
                    sourceExerciseID: UUID? = nil,
                    usesBodyweight: Bool = false,
                    performers: [PerformerLine] = []) {
            self.sourceExerciseID = sourceExerciseID
            self.name = name
            self.setCount = setCount
            self.topSetWeightKg = topSetWeightKg
            self.reps = reps
            self.usesBodyweight = usesBodyweight
            self.performers = performers
        }
    }

    /// A new record set in this workout. The summary must surface
    /// the exercise name, not just a bare weight and rep count.
    public struct PersonalRecordLine: Equatable, Sendable, Identifiable {
        public let exerciseName: String
        public let weightKg: Double
        public let reps: Int
        public let usesBodyweight: Bool
        public var id: String { "\(exerciseName)|\(weightKg)|\(reps)" }

        public init(exerciseName: String, weightKg: Double, reps: Int,
                    usesBodyweight: Bool = false) {
            self.exerciseName = exerciseName
            self.weightKg = weightKg
            self.reps = reps
            self.usesBodyweight = usesBodyweight
        }
    }

    /// A training partner's roll-up within a strength summary (feedback batch 3):
    /// their working sets, so partnered history shows what the partner did too.
    public struct PartnerSummary: Equatable, Sendable, Identifiable {
        public let name: String
        public let exercises: [ExerciseLine]
        public var id: String { name }

        public init(name: String, exercises: [ExerciseLine]) {
            self.name = name
            self.exercises = exercises
        }
    }

    public let kind: Kind
    /// SF Symbol for the workout, matching its history-list row glyph: the specific
    /// `CardioType.symbol` (run/walk/swim/boxing/…) for cardio, or
    /// `WorkoutSession.symbol` (dumbbell / bodyweight figure) for strength. Built by
    /// the builders so the summary header never falls back to a generic icon.
    public let symbol: String
    public let title: String
    public let date: Date
    public let durationSec: TimeInterval
    public let distanceM: Double?
    public let paceSecPerKm: Double?
    public let calories: Double?
    public let avgHR: Double?
    public let maxHR: Double?
    public let laps: Int?                     // swimming (round4b feedback #3)
    public let targetLaps: Int?
    public let totalVolumeKg: Double?        // strength
    public let setCount: Int                 // strength: owner working-set count
    public let totalReps: Int                // strength: owner working-set reps, summed
    public let exercises: [ExerciseLine]     // strength: owner's working sets
    /// Strength only: new all-time records set in this workout, in exercise order.
    public let personalRecords: [PersonalRecordLine]
    public let partners: [PartnerSummary]    // strength: each partner's working sets
    /// Fractional muscle-group volume credited by the owner's working sets.
    /// The summary view uses this for the same volume card shown during a workout.
    public let volume: [MuscleGroup: Double]
    /// Owner working sets that trained each muscle directly or indirectly.
    /// Unlike `volume`, these retain the role split so the summary diagram can
    /// use the same green/amber language as exercise and routine coverage.
    public let directSetsByMuscle: [MuscleGroup: Int]
    public let indirectSetsByMuscle: [MuscleGroup: Int]
    /// The same volume, partitioned by performer name. `Me` is the owner key;
    /// partner names are stable for the lifetime of a historical summary.
    public let volumeByPerformer: [String: [MuscleGroup: Double]]
    public let hr: [(t: TimeInterval, bpm: Double)]   // cardio chart
    public let route: [(lat: Double, lon: Double)]    // cardio map
    public let interval: IntervalSummary?             // HIIT/boxing structure
    public let cardioIntensity: CardioMinuteSummary?
    public let standardMETMinutes: Double?
    /// Manually logged vs live-recorded — the view shows a "Logged" tag (batch 6).
    public let isLogged: Bool
    /// Strength only: actual warm-up / cool-down time consumed, in seconds (batch 6).
    public let warmupSec: TimeInterval
    public let cooldownSec: TimeInterval
    /// Strength only: persisted HR capture metadata (nil for sessions saved before it existed).
    public let hrCoverage: HeartRateCoverage?
    /// Strength only: stored HR sample count, used when `hrCoverage` is absent.
    public let hrSampleCount: Int
    /// Strength only: the Watch/phone is still delivering the remaining HR measurements.
    public let hrCompletionPending: Bool
    /// Cardio only: the sport decides between pace, speed and time per 100.
    public let cardioType: CardioType?
    public let poolLengthMeters: Double?
    public let elevation: ElevationChange?
    /// Cardio only: opens the saved activity from the summary.
    public let workoutID: UUID?

    public init(kind: Kind,
                symbol: String = "figure.mixed.cardio",
                title: String,
                date: Date,
                durationSec: TimeInterval,
                distanceM: Double? = nil,
                paceSecPerKm: Double? = nil,
                calories: Double? = nil,
                avgHR: Double? = nil,
                maxHR: Double? = nil,
                laps: Int? = nil,
                targetLaps: Int? = nil,
                totalVolumeKg: Double? = nil,
                setCount: Int = 0,
                totalReps: Int = 0,
                exercises: [ExerciseLine] = [],
                personalRecords: [PersonalRecordLine] = [],
                partners: [PartnerSummary] = [],
                volume: [MuscleGroup: Double] = [:],
                directSetsByMuscle: [MuscleGroup: Int] = [:],
                indirectSetsByMuscle: [MuscleGroup: Int] = [:],
                volumeByPerformer: [String: [MuscleGroup: Double]] = [:],
                hr: [(t: TimeInterval, bpm: Double)] = [],
                route: [(lat: Double, lon: Double)] = [],
                interval: IntervalSummary? = nil,
                cardioIntensity: CardioMinuteSummary? = nil,
                standardMETMinutes: Double? = nil,
                isLogged: Bool = false,
                warmupSec: TimeInterval = 0,
                cooldownSec: TimeInterval = 0,
                hrCoverage: HeartRateCoverage? = nil,
                hrSampleCount: Int = 0,
                hrCompletionPending: Bool = false,
                cardioType: CardioType? = nil,
                poolLengthMeters: Double? = nil,
                elevation: ElevationChange? = nil,
                workoutID: UUID? = nil) {
        self.cardioType = cardioType
        self.poolLengthMeters = poolLengthMeters
        self.elevation = elevation
        self.workoutID = workoutID
        self.hrCoverage = hrCoverage
        self.hrSampleCount = hrSampleCount
        self.hrCompletionPending = hrCompletionPending
        self.kind = kind
        self.symbol = symbol
        self.title = title
        self.date = date
        self.durationSec = durationSec
        self.distanceM = distanceM
        self.paceSecPerKm = paceSecPerKm
        self.calories = calories
        self.avgHR = avgHR
        self.maxHR = maxHR
        self.laps = laps
        self.targetLaps = targetLaps
        self.totalVolumeKg = totalVolumeKg
        self.setCount = setCount
        self.totalReps = totalReps
        self.exercises = exercises
        self.personalRecords = personalRecords
        self.partners = partners
        self.volume = volume
        self.directSetsByMuscle = directSetsByMuscle
        self.indirectSetsByMuscle = indirectSetsByMuscle
        self.volumeByPerformer = volumeByPerformer
        self.hr = hr
        self.route = route
        self.interval = interval
        self.cardioIntensity = cardioIntensity
        self.standardMETMinutes = standardMETMinutes
        self.isLogged = isLogged
        self.warmupSec = warmupSec
        self.cooldownSec = cooldownSec
    }

    /// Strength only: whether HR observed enough of the session to trust the intensity split.
    /// `.incomplete` means missing samples (not low intensity) account for the unclassified time.
    public var hrCoverageState: HeartRateCoverageState {
        guard kind == .strength else { return .none }
        return HeartRateCoverageState.evaluate(summary: cardioIntensity,
                                               sampleCount: hrCoverage?.sampleCount ?? hrSampleCount)
    }

    /// Distinct, accessible wording for HR capture; missing samples are never "easy".
    public var hrCoveragePresentation: HeartRateCoveragePresentation? {
        guard kind == .strength else { return nil }
        return HeartRateCoveragePresentation.make(
            state: hrCoverageState, sampleCount: hrCoverage?.sampleCount ?? hrSampleCount,
            pending: hrCompletionPending)
    }

    // Tuple-typed arrays block Equatable synthesis, so compare element-wise.
    public static func == (lhs: WorkoutSummaryData, rhs: WorkoutSummaryData) -> Bool {
        lhs.kind == rhs.kind
            && lhs.symbol == rhs.symbol
            && lhs.title == rhs.title
            && lhs.date == rhs.date
            && lhs.durationSec == rhs.durationSec
            && lhs.distanceM == rhs.distanceM
            && lhs.paceSecPerKm == rhs.paceSecPerKm
            && lhs.elevation == rhs.elevation
            && lhs.calories == rhs.calories
            && lhs.avgHR == rhs.avgHR
            && lhs.maxHR == rhs.maxHR
            && lhs.laps == rhs.laps
            && lhs.targetLaps == rhs.targetLaps
            && lhs.totalVolumeKg == rhs.totalVolumeKg
            && lhs.setCount == rhs.setCount
            && lhs.totalReps == rhs.totalReps
            && lhs.exercises == rhs.exercises
            && lhs.personalRecords == rhs.personalRecords
            && lhs.partners == rhs.partners
            && lhs.volume == rhs.volume
            && lhs.directSetsByMuscle == rhs.directSetsByMuscle
            && lhs.indirectSetsByMuscle == rhs.indirectSetsByMuscle
            && lhs.volumeByPerformer == rhs.volumeByPerformer
            && lhs.hr.count == rhs.hr.count
            && zip(lhs.hr, rhs.hr).allSatisfy { $0 == $1 }
            && lhs.route.count == rhs.route.count
            && zip(lhs.route, rhs.route).allSatisfy { $0 == $1 }
            && lhs.interval == rhs.interval
            && lhs.cardioIntensity == rhs.cardioIntensity
            && lhs.standardMETMinutes == rhs.standardMETMinutes
            && lhs.isLogged == rhs.isLogged
            && lhs.warmupSec == rhs.warmupSec
            && lhs.cooldownSec == rhs.cooldownSec
    }

    // MARK: Builders

    /// Builds a strength summary from a finished (or in-progress) session.
    /// Cardio fields are nil; `exercises`/`setCount`/`totalVolumeKg` reflect the
    /// owner's working sets only. HR data comes from the optional `hrSamples`
    /// collected during the session (FR-2.3 strength HR).
    public static func from(session: WorkoutSession,
                            hrSamples: [HRSamplePoint] = [],
                            rule: PRRule = SettingsDefault.prRule,
                            formula: OneRepMaxFormula = SettingsDefault.oneRepMaxFormula) -> WorkoutSummaryData {
        // List every exercise the owner actually performed, in order. Previously
        // an exercise whose only sets were warmups was silently dropped, so a
        // logged movement could vanish from history (round4b feedback #7). Now we
        // keep any exercise with ≥1 owner set; the line still summarizes only the
        // owner's working (non-warmup) sets. Partner-only exercises are excluded.
        // Owner lines: every exercise with ≥1 owner set (warmup-only lines keep a
        // setCount of 0 rather than vanishing — round4b feedback #7).
        let exercises = lines(in: session, includePerformers: true) { $0.isOwnerSet }
        let setCount = exercises.reduce(0) { $0 + $1.setCount }
        let totalReps = exercises.reduce(0) { $0 + $1.reps.reduce(0, +) }
        let volume = session.orderedSets.reduce(into: [MuscleGroup: Double]()) { result, set in
            guard !set.isWarmup, set.isOwnerSet, let exercise = set.exercise else { return }
            for (group, credit) in exercise.volumeCredits where credit > 0 {
                result[group, default: 0] += credit
            }
        }
        var directSetsByMuscle: [MuscleGroup: Int] = [:]
        var indirectSetsByMuscle: [MuscleGroup: Int] = [:]
        for set in session.orderedSets {
            guard !set.isWarmup, set.isOwnerSet, let exercise = set.exercise else { continue }
            let direct = exercise.directMuscles.isEmpty
                ? MuscleGroup.canonicalize(exercise.primaryMuscles)
                : exercise.directMuscles
            let indirect = exercise.indirectMuscles.isEmpty
                ? MuscleGroup.canonicalize(exercise.secondaryMuscles).filter { !direct.contains($0) }
                : exercise.indirectMuscles
            for group in direct { directSetsByMuscle[group, default: 0] += 1 }
            for group in indirect { indirectSetsByMuscle[group, default: 0] += 1 }
        }
        let volumeByPerformer = session.orderedSets.reduce(into: [String: [MuscleGroup: Double]]()) { result, set in
            guard !set.isWarmup, set.reps > 0, let exercise = set.exercise else { return }
            let performer = set.isOwnerSet ? {
                #if os(Linux)
                "Me"
                #else
                String(localized: "Me", bundle: .module)
                #endif
            }() : (set.performedBy?.name ?? {
                #if os(Linux)
                "Partner"
                #else
                String(localized: "Partner", bundle: .module)
                #endif
            }())
            for (group, credit) in exercise.volumeCredits where credit > 0 {
                result[performer, default: [:]][group, default: 0] += credit
            }
        }
        // Partner lines: grouped by partner name, in first-appearance order
        // (feedback batch 3 — partnered history shows what the partner did too).
        var partnerOrder: [String] = []
        for set in session.orderedSets {
            guard let p = set.performedBy, !p.isMe else { continue }
            if !partnerOrder.contains(p.name) { partnerOrder.append(p.name) }
        }
        let partners: [PartnerSummary] = partnerOrder.map { name in
            PartnerSummary(name: name,
                           exercises: lines(in: session) { $0.performedBy?.name == name && !($0.performedBy?.isMe ?? true) })
        }
        let personalRecords = personalRecords(in: session, rule: rule, formula: formula)
        let sortedHR = (hrSamples.isEmpty ? session.hrSamplePoints : hrSamples).sorted { $0.t < $1.t }
        let bpmValues = sortedHR.map(\.bpm)
        return WorkoutSummaryData(
            kind: .strength,
            symbol: session.symbol,
            title: session.title,
            date: session.date,
            durationSec: session.duration,
            calories: nil,
            avgHR: bpmValues.isEmpty ? nil : bpmValues.reduce(0, +) / Double(bpmValues.count),
            maxHR: bpmValues.max(),
            totalVolumeKg: session.totalVolume,
            setCount: setCount,
            totalReps: totalReps,
            exercises: exercises,
            personalRecords: personalRecords,
            partners: partners,
            volume: volume,
            directSetsByMuscle: directSetsByMuscle,
            indirectSetsByMuscle: indirectSetsByMuscle,
            volumeByPerformer: volumeByPerformer,
            hr: sortedHR.map { (t: $0.t, bpm: $0.bpm) },
            cardioIntensity: session.intensitySummary,
            isLogged: session.isLogged,
            warmupSec: session.warmupSeconds,
            cooldownSec: session.cooldownSeconds,
            hrCoverage: session.hrCoverage,
            hrSampleCount: session.hrCoverage?.sampleCount ?? sortedHR.count,
            hrCompletionPending: session.hrCompletionPending
        )
    }

    /// Builds per-exercise lines for the sets matching `belongs`, keeping any
    /// exercise with ≥1 matching set (working sets summarize the line).
    /// `includePerformers` attaches every performer's sets to the line — only the
    /// owner's lines need it; a partner roll-up would otherwise repeat them.
    private static func lines(in session: WorkoutSession,
                              includePerformers: Bool = false,
                              belongs: (SetEntry) -> Bool) -> [ExerciseLine] {
        session.exercisesInOrder.compactMap { (ex) -> ExerciseLine? in
            let mine = session.orderedSets.filter { $0.exercise?.id == ex.id && belongs($0) }
            guard !mine.isEmpty else { return nil }
            let working = mine.filter { !$0.isWarmup }
            return ExerciseLine(name: ex.name,
                                setCount: working.count,
                                topSetWeightKg: working.map(\.effectiveLoadKg).max(),
                                reps: working.map(\.reps),
                                sourceExerciseID: ex.id,
                                usesBodyweight: working.contains { $0.usesBodyweight },
                                performers: includePerformers
                                    ? performerLines(in: session, exerciseID: ex.id) : [])
        }
    }

    /// New records set in this session, compared with the same exercise's
    /// earlier history. One line per exercise: the best progressive PR of the
    /// workout, so a ramp of PR sets does not flood the summary.
    private static func personalRecords(in session: WorkoutSession,
                                        rule: PRRule,
                                        formula: OneRepMaxFormula) -> [PersonalRecordLine] {
        session.exercisesInOrder.compactMap { exercise in
            let current = session.orderedSets
                .filter {
                    $0.exercise?.id == exercise.id && $0.isOwnerSet
                        && !$0.isWarmup && $0.reps > 0
                }
                .sorted { $0.order < $1.order }
            guard !current.isEmpty else { return nil }
            let prior = (exercise.sets ?? [])
                .filter {
                    $0.session?.id != session.id && $0.isOwnerSet
                        && !$0.isWarmup && $0.reps > 0 && $0.effectiveLoadKg > 0
                }
                .map(SetSample.from)
            let indices = PRCalculator.progressivePRIndices(
                current.map(SetSample.from), prior: prior, rule: rule, formula: formula)
            guard let index = indices.max(), current.indices.contains(index) else { return nil }
            let set = current[index]
            guard set.effectiveLoadKg > 0 else { return nil }
            return PersonalRecordLine(exerciseName: exercise.name,
                                      weightKg: set.effectiveLoadKg,
                                      reps: set.reps,
                                      usesBodyweight: set.usesBodyweight)
        }
    }

    /// Every performer's working sets for one exercise: the owner as "Me" first,
    /// then each partner in first-appearance order. Warm-ups are excluded, so a
    /// performer whose only sets were warm-ups is dropped rather than shown empty
    /// (field test 2026-08-18 #1).
    private static func performerLines(in session: WorkoutSession,
                                       exerciseID: UUID) -> [PerformerLine] {
        let working = session.orderedSets.filter { $0.exercise?.id == exerciseID && !$0.isWarmup }
        var result: [PerformerLine] = []
        let owner = working.filter { $0.isOwnerSet }
        if !owner.isEmpty {
            result.append(PerformerLine(name: "Me", isMe: true, sets: owner.map(setLine)))
        }
        var seen: Set<String> = []
        for set in working {
            guard let p = set.performedBy, !p.isMe, seen.insert(p.name).inserted else { continue }
            let theirs = working.filter { $0.performedBy?.name == p.name && !$0.isOwnerSet }
            result.append(PerformerLine(name: p.name, isMe: false, sets: theirs.map(setLine)))
        }
        return result
    }

    private static func setLine(_ set: SetEntry) -> SetLine {
        SetLine(weightKg: set.effectiveLoadKg, reps: set.reps, usesBodyweight: set.usesBodyweight)
    }

    /// Builds a cardio summary from a recorded/ingested cardio workout.
    /// Strength fields are nil/empty; HR + route series are carried as plain
    /// tuples so no `@Model` rows escape the value.
    public static func from(cardio: CardioWorkout) -> WorkoutSummaryData {
        let pace: Double? = cardio.distance.flatMap {
            CardioMath.paceSecPerKm(distanceMeters: $0, seconds: cardio.movingDuration)
        }
        return WorkoutSummaryData(
            kind: .cardio,
            symbol: cardio.typeValue.symbol,
            title: cardio.displayTitle,
            date: cardio.start,
            durationSec: cardio.movingDuration,
            distanceM: cardio.distance,
            paceSecPerKm: pace,
            calories: cardio.activeEnergy,
            avgHR: cardio.avgHeartRate,
            maxHR: cardio.maxHeartRate,
            laps: cardio.laps,
            targetLaps: cardio.targetLaps,
            totalVolumeKg: nil,
            setCount: 0,
            exercises: [],
            hr: cardio.heartRatePoints.map { (t: $0.t, bpm: $0.bpm) },
            route: cardio.routeFixes.map { (lat: $0.lat, lon: $0.lon) },
            interval: cardio.intervalSummary,
            cardioIntensity: cardio.intensitySummary,
            standardMETMinutes: cardio.standardMETMinutes,
            isLogged: cardio.isLogged,
            cardioType: cardio.typeValue,
            poolLengthMeters: cardio.activityDetail.poolLengthMeters,
            elevation: ElevationChange.along(cardio.routeFixes),
            workoutID: cardio.id
        )
    }
}
