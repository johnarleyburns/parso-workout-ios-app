import CadenceCore
import CadenceFeatures
import Foundation

public enum HomeRecommendationGoal: String, CaseIterable, Hashable, Sendable {
    case strength, cardio, yoga
}

public enum HomeRecommendationMode: String, Hashable, Sendable {
    case steady, intervals

    public var displayName: String {
        switch self {
        case .steady:
            #if os(Linux)
            return "Steady state"
            #else
            return String(localized: "Steady state", bundle: FeatureLocalization.bundle)
            #endif
        case .intervals:
            #if os(Linux)
            return "Intervals"
            #else
            return String(localized: "Intervals", bundle: FeatureLocalization.bundle)
            #endif
        }
    }
}

public enum HomeRecommendationIntensity: String, Hashable, Sendable {
    case easy, moderate, vigorous

    public var displayName: String {
        switch self {
        case .easy:
            #if os(Linux)
            return "Easy"
            #else
            return String(localized: "Easy", bundle: FeatureLocalization.bundle)
            #endif
        case .moderate:
            #if os(Linux)
            return "Moderate"
            #else
            return String(localized: "Moderate", bundle: FeatureLocalization.bundle)
            #endif
        case .vigorous:
            #if os(Linux)
            return "Vigorous"
            #else
            return String(localized: "Vigorous", bundle: FeatureLocalization.bundle)
            #endif
        }
    }
}

public struct HomeRecommendationInput: Equatable, Sendable {
    public let weeklySetsByMuscle: [MuscleGroup: Double]
    public let trackedMuscles: Set<MuscleGroup>
    public let weeklySetsGoal: Int
    public let cardioMinutes: Double
    public let cardioTargetMinutes: Double
    public let history: [HomeActivityHistoryEntry]
    public let excludedCardioTypes: Set<CardioType>
    public let weather: WorkoutWeatherSnapshot?
    public let now: Date
    public let calendar: Calendar
    public let recentRecommendationIDs: [String]
    public let preferredSetsPerExercise: Int
    public let trainingGoal: TrainingGoal
    public let preferredWorkoutStyle: SuggestedWorkoutStyle
    /// Today's scheduled activities (one-off or repeating). The engine treats
    /// them as already planned for the day and prefers a different modality.
    public let scheduledToday: [HomeScheduledActivity]
    public let enabledGoals: Set<HomeRecommendationGoal>
    public let yogaMinutes: Double
    public let yogaTargetMinutes: Double
    public let availableEquipment: Set<Equipment>?
    public let allowedEquipmentIDs: Set<String>?
    public let availableCardioTypes: Set<CardioType>?
    public let excludedMovementNames: Set<String>
    public let plannedCoverageByMuscle: [MuscleGroup: Double]
    public let plannedCardioMinutes: Double
    public let plannedYogaMinutes: Double
    public let recoveryConstrained: Bool
    public let goalsKnown: Bool
    /// What the Coach's Pick planner made for today. A strength recommendation
    /// is this workout, so iPhone and Watch offer the same one.
    public let coachPlan: WorkoutPlan?

    public init(weeklySetsByMuscle: [MuscleGroup: Double] = [:],
                trackedMuscles: Set<MuscleGroup> = MuscleGroup.defaultTracked,
                weeklySetsGoal: Int = 12,
                cardioMinutes: Double = 0,
                cardioTargetMinutes: Double = 150,
                history: [HomeActivityHistoryEntry] = [],
                excludedCardioTypes: Set<CardioType> = [],
                weather: WorkoutWeatherSnapshot? = nil,
                now: Date = Date(),
                calendar: Calendar = .current,
                recentRecommendationIDs: [String] = [],
                preferredSetsPerExercise: Int = 3,
                trainingGoal: TrainingGoal = .hypertrophy,
                preferredWorkoutStyle: SuggestedWorkoutStyle = .fitness,
                scheduledToday: [HomeScheduledActivity] = [],
                enabledGoals: Set<HomeRecommendationGoal> = Set(HomeRecommendationGoal.allCases),
                yogaMinutes: Double = 0,
                yogaTargetMinutes: Double = 0,
                availableEquipment: Set<Equipment>? = nil,
                allowedEquipmentIDs: Set<String>? = nil,
                availableCardioTypes: Set<CardioType>? = nil,
                excludedMovementNames: Set<String> = [],
                plannedCoverageByMuscle: [MuscleGroup: Double] = [:],
                plannedCardioMinutes: Double = 0,
                plannedYogaMinutes: Double = 0,
                recoveryConstrained: Bool = false,
                goalsKnown: Bool = true,
                coachPlan: WorkoutPlan? = nil) {
        self.coachPlan = coachPlan
        self.weeklySetsByMuscle = weeklySetsByMuscle
        self.trackedMuscles = trackedMuscles.isEmpty ? MuscleGroup.defaultTracked : trackedMuscles
        self.weeklySetsGoal = max(1, weeklySetsGoal)
        self.cardioMinutes = max(0, cardioMinutes)
        self.cardioTargetMinutes = max(1, cardioTargetMinutes)
        self.history = history
        self.excludedCardioTypes = excludedCardioTypes
        self.weather = weather
        self.now = now
        self.calendar = calendar
        self.recentRecommendationIDs = recentRecommendationIDs
        self.preferredSetsPerExercise = max(1, preferredSetsPerExercise)
        self.trainingGoal = trainingGoal
        self.preferredWorkoutStyle = preferredWorkoutStyle == .personalized
            ? .fitness : preferredWorkoutStyle
        self.scheduledToday = scheduledToday
        self.enabledGoals = enabledGoals
        self.yogaMinutes = max(0, yogaMinutes)
        self.yogaTargetMinutes = max(0, yogaTargetMinutes)
        self.availableEquipment = availableEquipment
        self.allowedEquipmentIDs = allowedEquipmentIDs
        self.availableCardioTypes = availableCardioTypes
        self.excludedMovementNames = excludedMovementNames
        self.plannedCoverageByMuscle = plannedCoverageByMuscle
        self.plannedCardioMinutes = max(0, plannedCardioMinutes)
        self.plannedYogaMinutes = max(0, plannedYogaMinutes)
        self.recoveryConstrained = recoveryConstrained
        self.goalsKnown = goalsKnown
    }
}

public enum HomeRecommendationChoice: Equatable, Sendable {
    case strength(routine: HomeStrengthRoutine)
    case cardio(type: CardioType, indoor: Bool)
    case yoga(flowName: String, minutes: Int, poseCount: Int)
    case goalAchieved
    case browse
}

public struct HomeRecommendation: Equatable, Sendable, Identifiable {
    public let id: String
    public let choice: HomeRecommendationChoice
    public let title: String
    public let reason: String
    public let contextNote: String?
    public let symbol: String
    public let durationMinutes: Int?
    public let sets: Int?
    public let isOutdoor: Bool
    public let timeOfDay: WorkoutTimeOfDay
    public let weather: WorkoutWeatherSnapshot?
    public let createdAt: Date
    public let mode: HomeRecommendationMode?
    public let intensity: HomeRecommendationIntensity?
    public let intervalRounds: Int?
    public let intervalWorkSeconds: Int?
    public let intervalRestSeconds: Int?
    public let targetMuscleGroups: [MuscleGroup]
    public let primaryMuscle: MuscleGroup?
    public let equipment: Equipment?
    public let evidence: [String]
    /// Cardio or yoga minutes still open this week.
    public let minutesToGoal: Int?

    public init(id: String, choice: HomeRecommendationChoice, title: String,
                reason: String, contextNote: String? = nil, symbol: String,
                durationMinutes: Int? = nil, sets: Int? = nil, isOutdoor: Bool,
                timeOfDay: WorkoutTimeOfDay, weather: WorkoutWeatherSnapshot? = nil,
                createdAt: Date,
                mode: HomeRecommendationMode? = nil,
                intensity: HomeRecommendationIntensity? = nil,
                intervalRounds: Int? = nil,
                intervalWorkSeconds: Int? = nil,
                intervalRestSeconds: Int? = nil,
                targetMuscleGroups: [MuscleGroup] = [],
                primaryMuscle: MuscleGroup? = nil,
                equipment: Equipment? = nil,
                evidence: [String] = [], minutesToGoal: Int? = nil) {
        self.id = id
        self.choice = choice
        self.title = title
        self.reason = reason
        self.contextNote = contextNote
        self.symbol = symbol
        self.durationMinutes = durationMinutes
        self.sets = sets
        self.isOutdoor = isOutdoor
        self.timeOfDay = timeOfDay
        self.weather = weather
        self.createdAt = createdAt
        self.mode = mode
        self.intensity = intensity
        self.intervalRounds = intervalRounds
        self.intervalWorkSeconds = intervalWorkSeconds
        self.intervalRestSeconds = intervalRestSeconds
        self.targetMuscleGroups = targetMuscleGroups
        self.primaryMuscle = primaryMuscle
        self.equipment = equipment
        self.evidence = evidence
        self.minutesToGoal = minutesToGoal
    }

    public var modality: HomeWorkoutModality {
        switch choice {
        case .strength, .goalAchieved, .browse: return .strength
        case .cardio: return .cardio
        case .yoga: return .yoga
        }
    }

    public var isCardio: Bool {
        if case .cardio = choice { return true }
        return false
    }

    /// The strength exercises, empty for anything else.
    public var exerciseNames: Set<String> {
        if case .strength(let routine) = choice { return Set(routine.exerciseNames) }
        return []
    }

    public var isGoalAchievement: Bool {
        if case .goalAchieved = choice { return true }
        return false
    }
}

public enum HomeRecommendationEngine {
    private struct Need {
        let goal: HomeRecommendationGoal
        let key: String
        let proportionalGap: Double
        let remaining: Double
        let strength: StrengthGap?
        /// The next muscles behind, to round out a strength workout.
        var otherGaps: [StrengthGap] = []
    }

    private struct StrengthGap {
        let group: MuscleGroup
        let current: Double
        let target: Double
        let planned: Double
        let remaining: Double
    }

    private struct Context {
        let input: HomeRecommendationInput
        let calendar: Calendar
        let now: Date
        let recent: Set<String>
        let eligibleHistory: [HomeActivityHistoryEntry]
        let weekEntries: [HomeActivityHistoryEntry]
        let lifts: Int
        let trainingDays: Int
        let lastByGoal: [HomeRecommendationGoal: Date]
        let timeOfDay: WorkoutTimeOfDay
        let matchesTypicalTime: Bool
        let habit: WorkoutTimeHabit
        let weatherIsUnsafe: Bool

        init(_ input: HomeRecommendationInput) {
            var calendar = input.calendar
            calendar.firstWeekday = 2
            calendar.minimumDaysInFirstWeek = 4
            self.input = input
            self.calendar = calendar
            self.now = input.now
            self.recent = Set(input.recentRecommendationIDs)
            self.timeOfDay = WorkoutTimeOfDay(date: input.now, calendar: calendar)
            self.weatherIsUnsafe = input.weather?.isOutdoorUnsafe == true

            let ownerHistory = input.history
                .filter { $0.isOwnerOnly && $0.date <= input.now }
                .sorted { $0.date > $1.date }
            var seen = Set<String>()
            var normalized: [HomeActivityHistoryEntry] = []
            for entry in ownerHistory {
                let key = [
                    entry.modality.rawValue,
                    String(Int(entry.date.timeIntervalSince1970)),
                    entry.cardioType?.rawValue ?? "-",
                    String(Int((entry.durationMinutes * 10).rounded()))
                ].joined(separator: "|")
                if seen.insert(key).inserted { normalized.append(entry) }
            }
            self.eligibleHistory = normalized
            if let week = calendar.dateInterval(of: .weekOfYear, for: input.now) {
                self.weekEntries = normalized.filter {
                    $0.date >= week.start && $0.date < week.end && $0.date <= input.now
                }
            } else {
                self.weekEntries = normalized.filter {
                    calendar.isDate($0.date, equalTo: input.now, toGranularity: .weekOfYear)
                }
            }
            self.lifts = self.weekEntries.filter { $0.modality == .strength }.count
            self.trainingDays = Set(self.weekEntries.map {
                calendar.startOfDay(for: $0.date)
            }).count
            var last: [HomeRecommendationGoal: Date] = [:]
            for entry in normalized {
                let goal: HomeRecommendationGoal
                switch entry.modality {
                case .strength: goal = .strength
                case .cardio: goal = .cardio
                case .yoga: goal = .yoga
                }
                if let existing = last[goal] {
                    if entry.date > existing { last[goal] = entry.date }
                } else {
                    last[goal] = entry.date
                }
            }
            self.lastByGoal = last
            let habit = WorkoutTimeHabit.make(from: normalized, now: input.now, calendar: calendar)
            self.habit = habit
            self.matchesTypicalTime = habit.typicalTimeOfDay == self.timeOfDay
        }
    }

    public static func recommend(input: HomeRecommendationInput) -> HomeRecommendation {
        let context = Context(input)
        guard input.goalsKnown else { return browseRecommendation(context: context) }
        let needs = orderedNeeds(context)
        let candidates = needs.flatMap { Self.candidates(for: $0, context: context) }
        if let pick = candidates.first(where: { !context.recent.contains($0.id) }) {
            return pick
        }
        if let pick = candidates.first { return pick }
        if needs.isEmpty {
            return achievementRecommendation(context: context)
        }
        return browseRecommendation(context: context)
    }

    public static func recommend<R: RandomNumberGenerator>(
        input: HomeRecommendationInput,
        using generator: inout R
    ) -> HomeRecommendation {
        // v3 section D: no cross-need randomization. The same evidence revision
        // yields one deterministic choice; recentRecommendationIDs selects the
        // next feasible candidate when the athlete asks for another.
        recommend(input: input)
    }

    public static func exerciseChoices(for group: MuscleGroup) -> [String] {
        exerciseChoicesByGroup[group] ?? ["\(group.displayName) Strength Exercise"]
    }

    private static let exerciseChoicesByGroup: [MuscleGroup: [String]] = [
        .chest: ["Bench Press", "Incline Dumbbell Bench Press", "Push-Up", "Cable Fly"],
        .lats: ["Lat Pulldown", "Pull-Up", "Barbell Row", "Seated Cable Row"],
        .middleBack: ["Seated Cable Row", "Chest-Supported Machine Row", "Inverted Row", "T-Bar Row"],
        .traps: ["Barbell Shrug", "Dumbbell Shrug", "Face Pull", "Rack Pull"],
        .shoulders: ["Overhead Press", "Seated Dumbbell Shoulder Press", "Dumbbell Lateral Raise", "Arnold Press"],
        .biceps: ["Dumbbell Curl", "Hammer Curl", "Cable Curl", "Barbell Curl"],
        .triceps: ["Triceps Pushdown", "Skull Crusher", "Close-Grip Bench Press", "Bench Dip"],
        .forearms: ["Wrist Curl", "Reverse Curl", "Hammer Curl", "Farmer's Carry"],
        .abdominals: ["Plank", "Hanging Leg Raise", "Cable Crunch", "Dead Bug"],
        .quadriceps: ["Back Squat", "Goblet Squat", "Leg Press", "Bulgarian Split Squat"],
        .hamstrings: ["Romanian Deadlift", "Lying Leg Curl", "Seated Leg Curl", "Good Morning"],
        .glutes: ["Hip Thrust", "Glute Bridge", "Back Squat", "Walking Lunge"],
        .calves: ["Standing Calf Raise", "Seated Calf Raise", "Jump Squat"],
        .lowerBack: ["Deadlift", "Back Extension", "Good Morning", "Superman"],
        .abductors: ["Hip Abduction Machine", "Lateral Bound", "Single-Leg Glute Bridge"],
        .adductors: ["Hip Adduction Machine", "Goblet Squat", "Cossack Squat"],
        .hipFlexors: ["Hanging Leg Raise", "Mountain Climber", "Dead Bug"],
        .neck: ["Neck Curl", "Neck Extension", "Band Pull-Apart"],
        .tibialis: ["Tibialis Raise", "Standing Calf Raise", "Step-Up"],
        .rotatorCuff: ["Cable External Rotation", "Band Pull-Apart", "Face Pull"],
    ]

    private static func orderedNeeds(_ context: Context) -> [Need] {
        let input = context.input
        guard input.goalsKnown else { return [] }
        let scheduledModalities = Set(input.scheduledToday.map(\.modality))
        var needs: [Need] = []

        if input.enabledGoals.contains(.strength),
           !scheduledModalities.contains(.strength),
           !input.recoveryConstrained {
            let target = Double(input.weeklySetsGoal)
            let gaps = input.trackedMuscles
                .sorted { MuscleGroup.canonicalIndex($0) < MuscleGroup.canonicalIndex($1) }
                .compactMap { group -> StrengthGap? in
                    let current = max(0, input.weeklySetsByMuscle[group] ?? 0)
                    let planned = max(0, input.plannedCoverageByMuscle[group] ?? 0)
                    let remaining = target - current - planned
                    guard remaining > 0.0001 else { return nil }
                    return StrengthGap(group: group, current: current, target: target,
                                       planned: planned, remaining: remaining)
                }
                .sorted { lhs, rhs in
                    let lp = lhs.remaining / lhs.target
                    let rp = rhs.remaining / rhs.target
                    if abs(lp - rp) > 0.000001 { return lp > rp }
                    return MuscleGroup.canonicalIndex(lhs.group) < MuscleGroup.canonicalIndex(rhs.group)
                }
            if let top = gaps.first {
                needs.append(Need(goal: .strength,
                                  key: "strength.\(top.group.rawValue)",
                                  proportionalGap: top.remaining / top.target,
                                  remaining: top.remaining,
                                  strength: top,
                                  otherGaps: Array(gaps.dropFirst())))
            }
        }

        if input.enabledGoals.contains(.cardio),
           !scheduledModalities.contains(.cardio),
           input.cardioTargetMinutes > 0 {
            let current = max(0, input.cardioMinutes)
            let target = max(1, input.cardioTargetMinutes)
            let planned = max(0, input.plannedCardioMinutes)
            let remaining = target - current - planned
            if remaining > 0.0001 {
                needs.append(Need(goal: .cardio, key: "cardio",
                                  proportionalGap: remaining / target,
                                  remaining: remaining, strength: nil))
            }
        }

        if input.enabledGoals.contains(.yoga),
           !scheduledModalities.contains(.yoga),
           input.yogaTargetMinutes > 0 {
            let planned = max(0, input.plannedYogaMinutes)
            let remaining = input.yogaTargetMinutes - max(0, input.yogaMinutes) - planned
            if remaining > 0.0001 {
                needs.append(Need(goal: .yoga, key: "yoga",
                                  proportionalGap: remaining / max(1, input.yogaTargetMinutes),
                                  remaining: remaining, strength: nil))
            }
        }

        return needs.sorted { lhs, rhs in
            if abs(lhs.proportionalGap - rhs.proportionalGap) > 0.000001 {
                return lhs.proportionalGap > rhs.proportionalGap
            }
            let lhsDate = context.lastByGoal[lhs.goal] ?? .distantPast
            let rhsDate = context.lastByGoal[rhs.goal] ?? .distantPast
            if lhsDate != rhsDate { return lhsDate < rhsDate }
            return lhs.key < rhs.key
        }
    }

    private static func candidates(for need: Need, context: Context) -> [HomeRecommendation] {
        switch need.goal {
        case .strength:
            guard let gap = need.strength else { return [] }
            return strengthCandidates(for: gap, others: need.otherGaps, context: context)
        case .cardio:
            return cardioCandidates(for: need, context: context)
        case .yoga:
            return yogaCandidates(for: need, context: context)
        }
    }

    // MARK: Strength

    /// How much an exercise must do for a muscle to be offered for it.
    private enum MuscleRole {
        /// Counts in full towards the weekly sets.
        case full
        /// Also the listed choices that count in part, such as a hanging leg raise for the abs.
        case fullOrPart
        /// Only the listed choices that merely support it, such as a deadlift for the lower back.
        case support
    }

    /// Exercises for a muscle, best first.
    private static func eligibleStrengthExercises(for group: MuscleGroup,
                                                  role: MuscleRole = .full,
                                                  context: Context) -> [ExerciseTemplate] {
        let input = context.input
        let excluded = Set(input.excludedMovementNames.map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        })
        let preferred = exerciseChoices(for: group).map { $0.lowercased() }
        let candidates = ExerciseLibrary.starter.filter { template in
            guard template.volumeEligible else { return false }
            let suggested = SuggestedExerciseCandidate(template: template)
            guard suggested.isResistanceExercise else { return false }
            let trainsGroup = template.directMuscles.contains(group)
                || template.primaryMuscleGroups.contains(group)
                || template.primaryMuscles.contains { MuscleGroup.canonical($0) == group }
            let isListed = preferred.contains(template.name.lowercased())
            let fits = switch role {
            case .full: trainsGroup
            case .fullOrPart: trainsGroup || isListed && template.indirectMuscles.contains(group)
            case .support: !trainsGroup && isListed && template.stabilizerMuscles.contains(group)
            }
            guard fits else { return false }
            guard !excluded.contains(template.name.lowercased()) else { return false }
            if let allowed = input.availableEquipment {
                guard let equipment = template.equipment, allowed.contains(equipment) else {
                    return false
                }
            }
            if let allowedIDs = input.allowedEquipmentIDs {
                guard EquipmentCatalog.allows(requiredSetup: template.requiredSetup,
                                              allowed: allowedIDs) else { return false }
            }
            return true
        }
        let byName = Dictionary(candidates.map { ($0.name.lowercased(), $0) },
                                uniquingKeysWith: { first, _ in first })
        var ordered: [ExerciseTemplate] = []
        var seen = Set<String>()
        for name in preferred {
            if let template = byName[name], seen.insert(template.name.lowercased()).inserted {
                ordered.append(template)
            }
        }
        for template in candidates.sorted(by: { $0.name < $1.name })
        where seen.insert(template.name.lowercased()).inserted {
            ordered.append(template)
        }
        return ordered
    }

    /// Exercises that train nothing but this muscle are one movement on other
    /// equipment, such as a back extension and a machine back extension: keep the
    /// first. Listed choices are varied by hand, and lifts for several muscles differ.
    private static func varied(_ templates: some Sequence<ExerciseTemplate>,
                               for group: MuscleGroup) -> [ExerciseTemplate] {
        let listed = Set(exerciseChoices(for: group).map { $0.lowercased() })
        var hasOne = false
        return templates.filter { template in
            guard template.directMuscles.count <= 1 else { return true }
            defer { hasOne = true }
            return !hasOne || listed.contains(template.name.lowercased())
        }
    }

    private static let backMuscles: Set<MuscleGroup> = [.lats, .middleBack, .traps, .lowerBack]

    private static func trainsBack(_ template: ExerciseTemplate) -> Bool {
        !backMuscles.isDisjoint(with: template.directMuscles + template.primaryMuscleGroups)
    }

    /// Tracked muscles that already reached their goal, least trained first. They
    /// round out a workout when nothing else is behind.
    private static func onTargetMuscles(gap: StrengthGap, others: [StrengthGap],
                                        context: Context) -> [MuscleGroup] {
        let behind = Set(others.map(\.group) + [gap.group])
        let sets = context.input.weeklySetsByMuscle
        return context.input.trackedMuscles.subtracting(behind).sorted {
            let (left, right) = (sets[$0] ?? 0, sets[$1] ?? 0)
            return left == right ? MuscleGroup.canonicalIndex($0) < MuscleGroup.canonicalIndex($1) : left < right
        }
    }

    private static func strengthCandidates(for gap: StrengthGap, others: [StrengthGap],
                                           context: Context) -> [HomeRecommendation] {
        let input = context.input
        if let coach = input.coachPlan, !coach.items.isEmpty {
            return [coachRecommendation(coach, gaps: [gap] + others, context: context)]
        }
        let eligible = eligibleStrengthExercises(for: gap.group, context: context)
        guard !eligible.isEmpty else { return [] }
        let reps = max(1, input.trainingGoal.firstPrescriptionReps)
        let preferredSets = max(1, input.preferredSetsPerExercise)
        let totalRemaining = max(1, Int(gap.remaining.rounded(.up)))
        let baseEvidence = evidenceLines(context: context, strengthGap: gap)

        if totalRemaining <= preferredSets {
            let sets = max(1, totalRemaining)
            return eligible.map { template in
                makeSingleMovementRecommendation(template: template, group: gap.group,
                                                 sets: sets, reps: reps,
                                                 gap: gap, context: context,
                                                 evidence: baseEvidence)
            }
        }

        let exerciseCount = max(2, Int(ceil(Double(totalRemaining) / Double(preferredSets))))
        var results: [HomeRecommendation] = []
        let choices = eligibleStrengthExercises(for: gap.group, role: .fullOrPart, context: context)
        let supporting = eligibleStrengthExercises(for: gap.group, role: .support, context: context)
        for offset in 0..<min(2, choices.count) {
            // Two exercises for the muscle furthest behind, then other muscles: a
            // workout is always a mix, never one muscle or only the back.
            var items: [PlanItem] = []
            var names = Set<String>()
            var backExercises = 0
            @discardableResult
            func add(_ template: ExerciseTemplate, sets: Int) -> Bool {
                let isBack = trainsBack(template)
                guard items.count < exerciseCount, !isBack || backExercises < 2,
                      names.insert(template.name.lowercased()).inserted else { return false }
                if isBack { backExercises += 1 }
                items.append(PlanItem(id: items.count, movement: template.name, reps: reps,
                                      targetSets: min(preferredSets, max(1, sets))))
                return true
            }
            var remaining = totalRemaining
            for template in varied(choices.dropFirst(offset), for: gap.group) + supporting
            where items.count < 2 && remaining > 0 {
                if add(template, sets: remaining) { remaining -= preferredSets }
            }
            guard !items.isEmpty else { continue }
            var groups = [gap.group]
            let keyLine = exerciseKeyLine(items.map(\.movement))
            for other in others.map({ ($0.group, Int($0.remaining.rounded(.up))) })
                + onTargetMuscles(gap: gap, others: others, context: context).map({ ($0, preferredSets) })
            where items.count < exerciseCount {
                let fits = eligibleStrengthExercises(for: other.0, context: context).dropFirst(offset)
                if fits.contains(where: { add($0, sets: other.1) }) { groups.append(other.0) }
            }
            let plannedSets = items.reduce(0) { $0 + ($1.targetSets ?? 0) }
            let planID = "v3.strength.routine.\(gap.group.rawValue).\(offset)."
                + items.map { slug($0.movement) }.joined(separator: ".")
            let plan = WorkoutPlan(id: planID,
                                   name: featureText("\(gap.group.displayName) Strength"),
                                   source: .coachSuggested,
                                   scheme: .strength,
                                   items: items)
            let routine = HomeStrengthRoutine(plan: plan,
                                              plannedSetTotal: plannedSets,
                                              style: input.preferredWorkoutStyle)
            let reason = String(
                localized: "\(gap.group.displayName) is \(totalRemaining) sets short (\(Int(gap.current.rounded())) of \(Int(gap.target.rounded())) done). \(keyLine) targets the gap.",
                bundle: FeatureLocalization.bundle)
            let duration = max(10, items.count * 10)
            results.append(HomeRecommendation(
                id: planID,
                choice: .strength(routine: routine),
                title: routine.title,
                reason: reason,
                contextNote: contextNote(for: .strength, context: context),
                symbol: "dumbbell.fill",
                durationMinutes: duration,
                sets: plannedSets,
                isOutdoor: false,
                timeOfDay: context.timeOfDay,
                weather: input.weather,
                createdAt: input.now,
                targetMuscleGroups: groups,
                primaryMuscle: gap.group,
                equipment: nil,
                evidence: baseEvidence))
        }
        return results
    }

    /// Starts the id of every recommendation made by the coach's planner.
    public static let coachIDPrefix = "v4.strength.coach."

    private static func coachRecommendation(_ coach: WorkoutPlan, gaps: [StrengthGap],
                                            context: Context) -> HomeRecommendation {
        let id = coachIDPrefix + coach.items.map { slug($0.movement) }.joined(separator: ".")
        let plan = WorkoutPlan(id: id, name: String(localized: "Coach's Pick", bundle: FeatureLocalization.bundle),
                               source: coach.source, scheme: coach.scheme, items: coach.items, notes: coach.notes,
                               flexibleScheme: coach.flexibleScheme, repLadder: coach.repLadder)
        let sets = coach.items.reduce(0) { $0 + ($1.targetSets ?? context.input.preferredSetsPerExercise) }
        let templates = coach.items.compactMap { ExerciseLibrary.template(matching: $0.movement) }
        // Speaks of the shortest muscle that this workout really trains.
        func trains(_ group: MuscleGroup) -> [String] {
            templates.filter { ($0.directMuscles + $0.indirectMuscles).contains(group) }.map(\.name)
        }
        let gap = gaps.first { !trains($0.group).isEmpty } ?? gaps[0]
        let closing = trains(gap.group)
        let (name, short) = (gap.group.displayName, max(1, Int(gap.remaining.rounded(.up))))
        let (done, goal) = (Int(gap.current.rounded()), Int(gap.target.rounded()))
        let reason = closing.isEmpty
            ? String(localized: "\(name) is \(short) sets short (\(done) of \(goal) done).",
                     bundle: FeatureLocalization.bundle)
            : String(localized: "\(name) is \(short) sets short (\(done) of \(goal) done). \(exerciseKeyLine(closing)) targets the gap.",
                     bundle: FeatureLocalization.bundle)
        let trained = Set(templates.flatMap(\.directMuscles)).subtracting([gap.group])
        return HomeRecommendation(
            id: id,
            choice: .strength(routine: HomeStrengthRoutine(plan: plan, plannedSetTotal: sets,
                                                           style: context.input.preferredWorkoutStyle)),
            title: plan.name, reason: reason,
            contextNote: contextNote(for: .strength, context: context),
            symbol: "dumbbell.fill", durationMinutes: max(10, coach.items.count * 10), sets: sets,
            isOutdoor: false, timeOfDay: context.timeOfDay, weather: context.input.weather,
            createdAt: context.input.now,
            targetMuscleGroups: [gap.group] + MuscleGroup.sorted(trained),
            primaryMuscle: gap.group, equipment: nil,
            evidence: evidenceLines(context: context, strengthGap: gap))
    }

    private static func makeSingleMovementRecommendation(template: ExerciseTemplate,
                                                         group: MuscleGroup,
                                                         sets: Int,
                                                         reps: Int,
                                                         gap: StrengthGap,
                                                         context: Context,
                                                         evidence: [String]) -> HomeRecommendation {
        let input = context.input
        let planID = "v3.strength.\(group.rawValue).\(slug(template.name)).\(sets)x\(reps)"
        let item = PlanItem(id: 0, movement: template.name, reps: reps, targetSets: sets)
        let plan = WorkoutPlan(id: planID, name: template.name,
                               source: .coachSuggested, scheme: .strength, items: [item])
        let routine = HomeStrengthRoutine(plan: plan, plannedSetTotal: sets,
                                          style: input.preferredWorkoutStyle)
        let reason = String(
            localized: "\(Int(gap.current.rounded())) of \(Int(gap.target.rounded())) \(group.displayName) sets done. \(sets) sets of \(template.name) at \(reps) reps would meet your goal.",
            bundle: FeatureLocalization.bundle)
        return HomeRecommendation(
            id: planID,
            choice: .strength(routine: routine),
            title: template.name,
            reason: reason,
            contextNote: contextNote(for: .strength, context: context),
            symbol: "dumbbell.fill",
            durationMinutes: nil,
            sets: sets,
            isOutdoor: false,
            timeOfDay: context.timeOfDay,
            weather: input.weather,
            createdAt: input.now,
            targetMuscleGroups: [group],
            primaryMuscle: group,
            equipment: template.equipment,
            evidence: evidence)
    }

    // MARK: Cardio

    private static func cardioCandidates(for need: Need,
                                         context: Context) -> [HomeRecommendation] {
        let input = context.input
        let minutes = suggestedCardioDuration(remaining: need.remaining, context: context)
        let canOutdoor = input.weather?.isOutdoorFriendly == true
            && context.timeOfDay != .night
        let available = input.availableCardioTypes
        let explicitlyAvailable: (CardioType) -> Bool = { type in
            available?.contains(type) ?? false
        }
        var options: [(CardioType, Bool)] = []
        if canOutdoor {
            for type in [CardioType.walk, .run] where !input.excludedCardioTypes.contains(type) {
                options.append((type, false))
            }
            if explicitlyAvailable(.cycle), !input.excludedCardioTypes.contains(.cycle) {
                options.append((.cycle, false))
            }
            if explicitlyAvailable(.swim), !input.excludedCardioTypes.contains(.swim) {
                options.append((.swim, false))
            }
        }
        var indoorOrder: [CardioType] = []
        if explicitlyAvailable(.cycle), !input.excludedCardioTypes.contains(.cycle) {
            indoorOrder.append(.cycle)
        }
        for type in [CardioType.walk, .run, .rowing, .elliptical, .stairClimber, .boxing]
        where !indoorOrder.contains(type) && !input.excludedCardioTypes.contains(type) {
            indoorOrder.append(type)
        }
        if explicitlyAvailable(.swim), !input.excludedCardioTypes.contains(.swim) {
            indoorOrder.append(.swim)
        }
        for type in indoorOrder {
            options.append((type, true))
        }
        return options.map { type, indoor in
            makeCardioRecommendation(type: type, indoor: indoor, minutes: minutes,
                                     need: need, context: context)
        }
    }

    private static func makeCardioRecommendation(type: CardioType,
                                                 indoor: Bool,
                                                 minutes: Int,
                                                 need: Need,
                                                 context: Context) -> HomeRecommendation {
        let input = context.input
        let title = cardioTitle(type: type, indoor: indoor)
        let gapMinutes = max(1, min(minutes, Int(need.remaining.rounded())))
        let firstLine: String
        if context.weatherIsUnsafe && indoor {
            let condition = HomeWeatherEligibility.conditionText(
                for: input.weather?.condition ?? .unknown)
            firstLine = String(localized: "\(condition) now — outdoor options are removed.",
                               bundle: FeatureLocalization.bundle)
        } else if context.lifts > 0 {
            firstLine = String(localized: "\(context.lifts) lifts in \(context.trainingDays) days.",
                               bundle: FeatureLocalization.bundle)
        } else {
            firstLine = String(localized: "Cardio is \(gapMinutes) minutes short of your weekly goal.",
                               bundle: FeatureLocalization.bundle)
        }
        let actionLine: String
        if indoor {
            if context.weatherIsUnsafe {
                actionLine = String(localized: "\(title) covers the last \(gapMinutes) min of your cardio goal.",
                                    bundle: FeatureLocalization.bundle)
            } else {
                actionLine = String(localized: "\(title) covers the last \(gapMinutes) min of your cardio goal from your history.",
                                    bundle: FeatureLocalization.bundle)
            }
        } else {
            let phrase: String
            switch type {
            case .walk: phrase = String(localized: "A walk", bundle: FeatureLocalization.bundle)
            case .run: phrase = String(localized: "A run", bundle: FeatureLocalization.bundle)
            case .cycle: phrase = String(localized: "A cycle", bundle: FeatureLocalization.bundle)
            default: phrase = title
            }
            actionLine = String(localized: "\(phrase) can cover the last \(gapMinutes) min of your cardio goal.",
                                bundle: FeatureLocalization.bundle)
        }
        let isBoxing = type == .boxing
        let mode: HomeRecommendationMode = isBoxing ? .intervals : .steady
        let intensity: HomeRecommendationIntensity = .moderate
        return HomeRecommendation(
            id: "v3.cardio.\(type.rawValue).\(indoor ? "indoor" : "outdoor")",
            choice: .cardio(type: type, indoor: indoor),
            title: title,
            reason: firstLine + " " + actionLine,
            contextNote: contextNote(for: .cardio, context: context),
            symbol: cardioSymbol(type: type, indoor: indoor),
            durationMinutes: minutes,
            sets: nil,
            isOutdoor: !indoor,
            timeOfDay: context.timeOfDay,
            weather: input.weather,
            createdAt: input.now,
            mode: mode,
            intensity: intensity,
            intervalRounds: isBoxing ? 6 : nil,
            intervalWorkSeconds: isBoxing ? 120 : nil,
            intervalRestSeconds: isBoxing ? 60 : nil,
            targetMuscleGroups: [],
            primaryMuscle: nil,
            equipment: nil,
            evidence: evidenceLines(context: context, strengthGap: nil),
            minutesToGoal: max(1, Int(need.remaining.rounded())))
    }

    // MARK: Yoga

    private static func yogaCandidates(for need: Need,
                                       context: Context) -> [HomeRecommendation] {
        let minutes = max(10, min(60, Int(need.remaining.rounded())))
        let poses = max(3, min(12, minutes / 3))
        let flow = String(localized: "Evening flow", bundle: FeatureLocalization.bundle)
        let reason = String(
            localized: "Yoga is \(Int(need.remaining.rounded())) minutes short of your weekly goal. \(flow) covers \(minutes) minutes.",
            bundle: FeatureLocalization.bundle)
        return [HomeRecommendation(
            id: "v3.yoga.evening-flow",
            choice: .yoga(flowName: flow, minutes: minutes, poseCount: poses),
            title: flow,
            reason: reason,
            contextNote: contextNote(for: .yoga, context: context),
            symbol: "figure.yoga",
            durationMinutes: minutes,
            sets: nil,
            isOutdoor: false,
            timeOfDay: context.timeOfDay,
            weather: context.input.weather,
            createdAt: context.now,
            mode: nil,
            intensity: HomeRecommendationIntensity.easy,
            targetMuscleGroups: [],
            primaryMuscle: nil,
            equipment: nil,
            evidence: evidenceLines(context: context, strengthGap: nil),
            minutesToGoal: max(1, Int(need.remaining.rounded())))]
    }

    // MARK: Achieved / browse

    private static func achievementRecommendation(context: Context) -> HomeRecommendation {
        let input = context.input
        let reason = String(
            localized: "All enabled weekly goals are met. Review your totals for the week.",
            bundle: FeatureLocalization.bundle)
        return HomeRecommendation(
            id: "v3.goals.achieved",
            choice: .goalAchieved,
            title: String(localized: "Weekly goals met", bundle: FeatureLocalization.bundle),
            reason: reason,
            contextNote: nil,
            symbol: "checkmark.circle.fill",
            durationMinutes: nil,
            sets: nil,
            isOutdoor: false,
            timeOfDay: context.timeOfDay,
            weather: input.weather,
            createdAt: input.now,
            targetMuscleGroups: [],
            primaryMuscle: nil,
            equipment: nil,
            evidence: evidenceLines(context: context, strengthGap: nil))
    }

    private static func browseRecommendation(context: Context) -> HomeRecommendation {
        let reason = String(
            localized: "No eligible movement matched your current equipment and exclusions. Browse routines to choose a session.",
            bundle: FeatureLocalization.bundle)
        return HomeRecommendation(
            id: "v3.browse.routines",
            choice: .browse,
            title: String(localized: "Browse routines", bundle: FeatureLocalization.bundle),
            reason: reason,
            contextNote: nil,
            symbol: "list.bullet",
            durationMinutes: nil,
            sets: nil,
            isOutdoor: false,
            timeOfDay: context.timeOfDay,
            weather: context.input.weather,
            createdAt: context.now,
            targetMuscleGroups: [],
            primaryMuscle: nil,
            equipment: nil,
            evidence: evidenceLines(context: context, strengthGap: nil))
    }

    // MARK: Helpers

    private static func contextNote(for goal: HomeRecommendationGoal,
                                    context: Context) -> String? {
        let input = context.input
        var notes: [String] = []
        if let scheduled = input.scheduledToday.first {
            if scheduled.modality.rawValue == goal.rawValue {
                notes.append(String(
                    localized: "Today's schedule already includes \(scheduled.title) (\(scheduled.modality.rawValue)).",
                    bundle: FeatureLocalization.bundle))
            } else {
                notes.append(String(
                    localized: "Different from today's scheduled workout: \(scheduled.title).",
                    bundle: FeatureLocalization.bundle))
            }
        }
        if context.matchesTypicalTime {
            notes.append(String(
                localized: "Matches your usual \(context.timeOfDay.displayName) routine.",
                bundle: FeatureLocalization.bundle))
        }
        if let weather = input.weather {
            if weather.isOutdoorUnsafe {
                let hazard = weather.outdoorUnsafeReason ?? "weather"
                notes.append(String(localized: "Indoor session — \(hazard).",
                                    bundle: FeatureLocalization.bundle))
                if goal == .cardio {
                    notes.append(String(localized: "Outdoor suggestion removed — \(hazard).",
                                        bundle: FeatureLocalization.bundle))
                }
            } else if goal == .cardio, weather.isOutdoorFriendly {
                notes.append(String(localized: "Good outdoor conditions.",
                                    bundle: FeatureLocalization.bundle))
            }
        }
        return notes.isEmpty ? nil : notes.joined(separator: " ")
    }

    private static func evidenceLines(context: Context,
                                      strengthGap: StrengthGap?) -> [String] {
        let input = context.input
        var lines: [String] = []
        lines.append(String(localized: "This week: \(context.lifts) lifts on \(context.trainingDays) days.",
                            bundle: FeatureLocalization.bundle))
        let cardioCurrent = Int(input.cardioMinutes.rounded())
        let cardioTarget = Int(input.cardioTargetMinutes.rounded())
        lines.append(String(localized: "Cardio: \(cardioCurrent) of \(cardioTarget) moderate minutes.",
                            bundle: FeatureLocalization.bundle))
        if let strengthGap {
            lines.append(String(
                localized: "Strength: \(strengthGap.group.displayName) \(Int(strengthGap.current.rounded())) of \(Int(strengthGap.target.rounded())) sets, \(Int(strengthGap.planned.rounded())) planned today.",
                bundle: FeatureLocalization.bundle))
        }
        let dates = trainingDateText(context)
        if !dates.isEmpty {
            lines.append(String(localized: "Training dates: \(dates).",
                                bundle: FeatureLocalization.bundle))
        }
        var exclusions: [String] = input.excludedCardioTypes.map(\.displayName)
        exclusions.append(contentsOf: input.excludedMovementNames.sorted())
        if !exclusions.isEmpty {
            lines.append(String(localized: "Exclusions: \(exclusions.joined(separator: ", ")).",
                                bundle: FeatureLocalization.bundle))
        }
        return lines
    }

    private static func trainingDateText(_ context: Context) -> String {
        let days = Set(context.weekEntries.map { context.calendar.startOfDay(for: $0.date) }).sorted()
        guard !days.isEmpty else { return "" }
        let formatter = DateFormatter()
        formatter.calendar = context.calendar
        formatter.timeZone = context.calendar.timeZone
        formatter.locale = Locale.current
        formatter.setLocalizedDateFormatFromTemplate("EEEMMMd")
        return days.map { formatter.string(from: $0) }.joined(separator: ", ")
    }

    private static func exerciseKeyLine(_ names: [String]) -> String {
        guard !names.isEmpty else { return "" }
        if names.count <= 2 { return names.joined(separator: ", ") }
        return names.prefix(2).joined(separator: ", ") + " +\(names.count - 2)"
    }

    private static func suggestedCardioDuration(remaining: Double, context: Context) -> Int {
        if remaining <= 60 {
            let rounded = Int((remaining / 5).rounded()) * 5
            return min(60, max(15, rounded))
        }
        var calendar = context.calendar
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        let today = calendar.startOfDay(for: context.now)
        var daysLeft = 1
        if let week = calendar.dateInterval(of: .weekOfYear, for: context.now) {
            daysLeft = max(1, calendar.dateComponents([.day], from: today, to: week.end).day ?? 1)
        }
        let perDay = remaining / Double(daysLeft)
        let rounded = Int((perDay / 5).rounded(.up)) * 5
        return min(60, max(15, rounded))
    }

    private static func cardioTitle(type: CardioType, indoor: Bool) -> String {
        if indoor {
            switch type {
            case .run:
                #if os(Linux)
                return "Treadmill run"
                #else
                return String(localized: "Treadmill run", bundle: FeatureLocalization.bundle)
                #endif
            case .walk:
                #if os(Linux)
                return "Indoor walk"
                #else
                return String(localized: "Indoor walk", bundle: FeatureLocalization.bundle)
                #endif
            case .cycle:
                #if os(Linux)
                return "Indoor cycling"
                #else
                return String(localized: "Indoor cycling", bundle: FeatureLocalization.bundle)
                #endif
            case .rowing:
                #if os(Linux)
                return "Indoor rowing"
                #else
                return String(localized: "Indoor rowing", bundle: FeatureLocalization.bundle)
                #endif
            case .elliptical:
                #if os(Linux)
                return "Elliptical"
                #else
                return String(localized: "Elliptical", bundle: FeatureLocalization.bundle)
                #endif
            case .stairClimber:
                #if os(Linux)
                return "Stairs"
                #else
                return String(localized: "Stairs", bundle: FeatureLocalization.bundle)
                #endif
            case .boxing:
                #if os(Linux)
                return "Boxing"
                #else
                return String(localized: "Boxing", bundle: FeatureLocalization.bundle)
                #endif
            case .swim:
                #if os(Linux)
                return "Swim"
                #else
                return String(localized: "Swim", bundle: FeatureLocalization.bundle)
                #endif
            default:
                return type.displayName
            }
        }
        switch type {
        case .walk:
            #if os(Linux)
            return "Brisk outdoor walk"
            #else
            return String(localized: "Brisk outdoor walk", bundle: FeatureLocalization.bundle)
            #endif
        case .run:
            #if os(Linux)
            return "Outdoor run"
            #else
            return String(localized: "Outdoor run", bundle: FeatureLocalization.bundle)
            #endif
        case .cycle:
            #if os(Linux)
            return "Outdoor cycle"
            #else
            return String(localized: "Outdoor cycle", bundle: FeatureLocalization.bundle)
            #endif
        default:
            return type.displayName
        }
    }

    private static func cardioSymbol(type: CardioType, indoor: Bool) -> String {
        if indoor {
            switch type {
            case .cycle: return "figure.indoor.cycle"
            case .rowing: return "figure.rower"
            case .elliptical: return "figure.elliptical"
            case .stairClimber: return "figure.stairs"
            case .boxing: return "figure.boxing"
            case .swim: return "figure.pool.swim"
            case .hiit: return "figure.highintensity.intervaltraining"
            default: return type.symbol
            }
        }
        return type.symbol
    }

    private static func slug(_ value: String) -> String {
        value.lowercased()
            .map { $0.isLetter || $0.isNumber ? String($0) : "-" }
            .joined()
            .split(separator: "-")
            .joined(separator: "-")
    }

    /// Builds the starter candidate projection during background store
    /// preparation. Without this the first recommendation's lazy static paid
    /// the full catalog map while the Home card was waiting to render.
    public static func prewarm() {
        _ = ExerciseLibrary.starter
    }
}

/// UserDefaults-backed recency history. It stores only recommendation IDs and
/// timestamps, never workout content, and is independent of SwiftData/export.
public enum HomeRecommendationHistoryStore {
    public static let storageKey = "home.recommendation.recent.v1"
    private static let maximumEntries = 12
    private static let retention: TimeInterval = 30 * 24 * 60 * 60

    private struct Entry: Codable {
        let id: String
        let shownAt: Date
    }

    public static func recentIDs(defaults: UserDefaults = .standard,
                                 now: Date = Date()) -> [String] {
        entries(defaults: defaults)
            .filter { now.timeIntervalSince($0.shownAt) <= retention }
            .sorted { $0.shownAt > $1.shownAt }
            .map(\.id)
    }

    public static func record(id: String, defaults: UserDefaults = .standard,
                              now: Date = Date()) {
        var list = entries(defaults: defaults).filter {
            now.timeIntervalSince($0.shownAt) <= retention && $0.id != id
        }
        list.insert(Entry(id: id, shownAt: now), at: 0)
        list = Array(list.sorted { $0.shownAt > $1.shownAt }.prefix(maximumEntries))
        guard let data = try? JSONEncoder().encode(list) else { return }
        defaults.set(data, forKey: storageKey)
    }

    public static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }

    private static func entries(defaults: UserDefaults) -> [Entry] {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([Entry].self, from: data) else { return [] }
        return decoded
    }
}
