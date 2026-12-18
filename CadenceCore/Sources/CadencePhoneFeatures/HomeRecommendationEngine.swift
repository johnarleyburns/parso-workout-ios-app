import CadenceCore
import Foundation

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
                scheduledToday: [HomeScheduledActivity] = []) {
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
    }
}

public enum HomeRecommendationChoice: Equatable, Sendable {
    case strength(routine: HomeStrengthRoutine)
    case cardio(type: CardioType, indoor: Bool)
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

    public init(id: String, choice: HomeRecommendationChoice, title: String,
                reason: String, contextNote: String? = nil, symbol: String,
                durationMinutes: Int? = nil, sets: Int? = nil, isOutdoor: Bool,
                timeOfDay: WorkoutTimeOfDay, weather: WorkoutWeatherSnapshot? = nil,
                createdAt: Date) {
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
    }

    public var modality: HomeWorkoutModality {
        switch choice {
        case .strength: return .strength
        case .cardio: return .cardio
        }
    }

    public var isCardio: Bool {
        if case .cardio = choice { return true }
        return false
    }
}

public enum HomeRecommendationEngine {
    private struct Candidate {
        let recommendation: HomeRecommendation
        let score: Double
        var id: String { recommendation.id }
    }

    public static func recommend(input: HomeRecommendationInput) -> HomeRecommendation {
        var generator = SystemRandomNumberGenerator()
        return recommend(input: input, using: &generator)
    }

    public static func recommend<R: RandomNumberGenerator>(
        input: HomeRecommendationInput,
        using generator: inout R
    ) -> HomeRecommendation {
        let habit = WorkoutTimeHabit.make(from: input.history, now: input.now,
                                          calendar: input.calendar)
        let all = candidates(input: input, habit: habit)
        let recent = Set(input.recentRecommendationIDs)
        let fresh = all.filter { !recent.contains($0.id) }
        let pool = fresh.isEmpty ? all : fresh
        let sorted = pool.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            return $0.id < $1.id
        }
        guard let top = sorted.first else {
            return fallbackRecommendation(input: input)
        }

        // A bounded surprise roll occasionally promotes a fresh, reasonably
        // scored outside-the-top-band candidate. Otherwise choose within the
        // top band so injected randomness varies equally good picks.
        let surpriseRoll = unit(&generator)
        var band: [Candidate]
        if surpriseRoll > 0.8, sorted.count > 1 {
            let surprise = sorted.dropFirst().filter { $0.score >= top.score - 35 }
            band = surprise.isEmpty ? Array(sorted.dropFirst()) : Array(surprise)
        } else {
            let topBand = sorted.filter { $0.score >= top.score - 8 }
            band = topBand.isEmpty ? [top] : topBand
        }
        let pickRoll = unit(&generator)
        let index = min(band.count - 1, max(0, Int(pickRoll * Double(band.count))))
        return band[index].recommendation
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

    private static func candidates(input: HomeRecommendationInput,
                                   habit: WorkoutTimeHabit) -> [Candidate] {
        let currentTime = WorkoutTimeOfDay(date: input.now, calendar: input.calendar)
        let matchesTypicalTime = habit.typicalTimeOfDay == currentTime
        let didStrengthToday = input.history.contains {
            $0.modality == .strength && input.calendar.isDate($0.date, inSameDayAs: input.now)
        }
        let didCardioToday = input.history.contains {
            $0.modality == .cardio && input.calendar.isDate($0.date, inSameDayAs: input.now)
        }
        let scheduledModalities = Set(input.scheduledToday.map(\.modality))
        let target = Double(input.weeklySetsGoal)
        var results: [Candidate] = []
        let groups = input.trackedMuscles.sorted {
            MuscleGroup.canonicalIndex($0) < MuscleGroup.canonicalIndex($1)
        }
        let deficits = Dictionary(uniqueKeysWithValues: groups.map { group in
            (group, max(0, target - max(0, input.weeklySetsByMuscle[group] ?? 0)))
        })
        let deficitGroups = groups
            .filter { (deficits[$0] ?? 0) > 0 }
            .sorted { lhs, rhs in
                let l = deficits[lhs] ?? 0
                let r = deficits[rhs] ?? 0
                if abs(l - r) > 0.001 { return l > r }
                return MuscleGroup.canonicalIndex(lhs) < MuscleGroup.canonicalIndex(rhs)
            }
        let maxDeficit = deficits.values.max() ?? 0
        let normalizedStrength = maxDeficit / target
        var strengthScore = normalizedStrength * 100
        switch currentTime {
        case .morning: strengthScore += 2
        case .afternoon: strengthScore += 1
        case .evening: strengthScore += 6
        case .night: strengthScore += 5
        }
        if matchesTypicalTime && habit.typicalModality == .strength { strengthScore += 8 }
        if didStrengthToday { strengthScore -= 14 }
        // A scheduled strength session already covers the day's strength work.
        // A large penalty keeps an available different modality ahead of a
        // duplicate Lift while still allowing strength when nothing else can
        // be recommended.
        if scheduledModalities.contains(.strength) { strengthScore -= 200 }
        if input.weather?.isOutdoorUnsafe == true { strengthScore += 1 }

        let strengthReason: String
        if deficitGroups.isEmpty {
            strengthReason = "A full-body strength routine to keep your weekly coverage balanced."
        } else if deficitGroups.count == 1, let only = deficitGroups.first {
            strengthReason = "\(only.displayName) is \(formatSets(deficits[only] ?? 0)) sets short of this week's target — this full routine targets the gap."
        } else {
            let names = deficitGroups.prefix(2).map(\.displayName)
                .formatted(.list(type: .and))
            strengthReason = "Targets this week's biggest gaps in \(names) with a full strength routine."
        }
        var strengthNotes: [String] = []
        if matchesTypicalTime && habit.typicalModality == .strength {
            strengthNotes.append("Matches your usual routine.")
        }
        if input.weather?.isOutdoorUnsafe == true {
            let unsafe = input.weather?.outdoorUnsafeReason ?? "weather"
            strengthNotes.append("Indoor session — \(unsafe).")
        }
        if let scheduleNote = scheduledContextNote(input: input, modality: .strength) {
            strengthNotes.append(scheduleNote)
        }
        let strengthContextNote = strengthNotes.isEmpty ? nil : strengthNotes.joined(separator: " ")
        let generatedRoutines = strengthRoutines(input: input)
        let routines = generatedRoutines.isEmpty
            ? [HomeStrengthRoutine.fallback(
                preferredSets: input.preferredSetsPerExercise,
                goal: input.trainingGoal)]
            : generatedRoutines
        for (index, routine) in routines.enumerated() {
            let id = "strength.routine.\(index)."
                + routine.exerciseNames.map { slug($0) }.joined(separator: ".")
            let recommendation = HomeRecommendation(
                id: id,
                choice: .strength(routine: routine),
                title: routine.title,
                reason: strengthReason,
                contextNote: strengthContextNote,
                symbol: "dumbbell.fill",
                durationMinutes: nil,
                sets: routine.plannedSetTotal,
                isOutdoor: false,
                timeOfDay: currentTime,
                weather: input.weather,
                createdAt: input.now)
            results.append(Candidate(recommendation: recommendation, score: strengthScore))
        }

        let remainingCardio = max(0, input.cardioTargetMinutes - input.cardioMinutes)
        let normalizedCardio = remainingCardio / max(1, input.cardioTargetMinutes)
        let duration = suggestedCardioDuration(remaining: remainingCardio, input: input)
        let specs: [(CardioType, Bool)] = [
            (.run, false), (.walk, false), (.cycle, false),
            (.run, true), (.walk, true), (.cycle, true),
            (.rowing, true), (.elliptical, true), (.stairClimber, true),
            (.boxing, true), (.swim, true),
        ]
        for (type, indoor) in specs where !input.excludedCardioTypes.contains(type) {
            if !indoor {
                if currentTime == .night { continue }
                if input.weather?.isOutdoorUnsafe == true { continue }
            }
            var score = normalizedCardio * 100
            score += indoor ? 1 : 0
            switch currentTime {
            case .morning: score += indoor ? 2 : 10
            case .afternoon: score += indoor ? 1 : 5
            case .evening: score += indoor ? 4 : 1
            case .night: score += indoor ? 3 : 0
            }
            if matchesTypicalTime && habit.typicalModality == .cardio { score += 8 }
            if didCardioToday { score -= 14 }
            if scheduledModalities.contains(.cardio) { score -= 200 }
            if recentSameCardio(type: type, input: input) { score -= 4 }
            if input.weather?.isOutdoorUnsafe == true {
                if indoor { score += 6 }
            } else if !indoor, input.weather?.isOutdoorFriendly == true {
                score += 4
            }

            let title = cardioTitle(type: type, indoor: indoor, time: currentTime)
            let reason: String
            if remainingCardio > 0 {
                reason = "Cardio is \(Int(remainingCardio.rounded(.up))) minutes short of this week's target."
            } else {
                reason = "Cardio is on target — this keeps your week balanced."
            }
            var notes: [String] = []
            if !indoor, let weather = input.weather, weather.isOutdoorFriendly {
                if let feel = weather.temperatureFeel {
                    notes.append("\(feel.capitalized) and \(weather.condition.displayName) — good for outdoors.")
                } else {
                    notes.append("Good outdoor conditions.")
                }
            }
            if indoor, let weather = input.weather, weather.isOutdoorUnsafe {
                let unsafe = weather.outdoorUnsafeReason ?? "weather"
                notes.append("Indoor session — \(unsafe).")
            }
            if matchesTypicalTime && habit.typicalModality == .cardio {
                notes.append("Matches your usual routine.")
            }
            if let scheduleNote = scheduledContextNote(input: input, modality: .cardio) {
                notes.append(scheduleNote)
            }
            let recommendation = HomeRecommendation(
                id: "cardio.\(type.rawValue).\(indoor ? "indoor" : "outdoor")",
                choice: .cardio(type: type, indoor: indoor),
                title: title,
                reason: reason,
                contextNote: notes.isEmpty ? nil : notes.joined(separator: " "),
                symbol: type.symbol,
                durationMinutes: duration,
                sets: nil,
                isOutdoor: !indoor,
                timeOfDay: currentTime,
                weather: input.weather,
                createdAt: input.now)
            results.append(Candidate(recommendation: recommendation, score: score))
        }
        return results
    }

    private static func scheduledContextNote(input: HomeRecommendationInput,
                                             modality: HomeWorkoutModality) -> String? {
        guard let scheduled = input.scheduledToday.first else { return nil }
        if scheduled.modality == modality {
            return "Today's schedule already includes \(scheduled.title) (\(scheduled.modality.rawValue))."
        }
        return "Different from today's scheduled workout: \(scheduled.title)."
    }

    private static func suggestedCardioDuration(remaining: Double,
                                                input: HomeRecommendationInput) -> Int {
        guard remaining > 0 else { return 20 }
        var calendar = input.calendar
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        let today = calendar.startOfDay(for: input.now)
        var daysLeft = 1
        if let week = calendar.dateInterval(of: .weekOfYear, for: input.now) {
            daysLeft = max(1, calendar.dateComponents([.day], from: today, to: week.end).day ?? 1)
        }
        let perDay = remaining / Double(daysLeft)
        let rounded = Int((perDay / 5).rounded(.up)) * 5
        return min(60, max(15, rounded))
    }

    private static func recentSameCardio(type: CardioType,
                                         input: HomeRecommendationInput) -> Bool {
        let cutoff = input.now.addingTimeInterval(-3 * 24 * 60 * 60)
        return input.history.contains {
            $0.modality == .cardio && $0.cardioType == type
            && $0.date <= input.now && $0.date >= cutoff
        }
    }

    private static func cardioTitle(type: CardioType, indoor: Bool,
                                    time: WorkoutTimeOfDay) -> String {
        if indoor {
            switch type {
            case .run: return "Treadmill Run"
            case .walk: return "Indoor Walk"
            case .cycle: return "Indoor Cycle"
            case .rowing: return "Indoor Rowing"
            default: return type.displayName
            }
        }
        return "\(time.displayName.capitalized) \(type.displayName)"
    }

    private static func formatSets(_ value: Double) -> String {
        if abs(value.rounded() - value) < 0.05 { return String(Int(value.rounded())) }
        return String(format: "%.1f", value)
    }

    private static func slug(_ value: String) -> String {
        value.lowercased()
            .map { $0.isLetter || $0.isNumber ? String($0) : "-" }
            .joined()
            .split(separator: "-")
            .joined(separator: "-")
    }

    private static func unit<R: RandomNumberGenerator>(_ generator: inout R) -> Double {
        Double(generator.next()) / Double(UInt64.max)
    }

    private static func fallbackRecommendation(input: HomeRecommendationInput) -> HomeRecommendation {
        let time = WorkoutTimeOfDay(date: input.now, calendar: input.calendar)
        let routine = HomeStrengthRoutine.fallback(
            preferredSets: input.preferredSetsPerExercise,
            goal: input.trainingGoal)
        return HomeRecommendation(
            id: "strength.fallback",
            choice: .strength(routine: routine),
            title: routine.title,
            reason: "Start with a balanced full-body strength routine this week.",
            contextNote: nil,
            symbol: "dumbbell.fill",
            durationMinutes: nil,
            sets: routine.plannedSetTotal,
            isOutdoor: false,
            timeOfDay: time,
            weather: input.weather,
            createdAt: input.now)
    }

    /// Routines are produced by the same capped coach generator used by Lift.
    /// A second variant excludes the first routine's movements so "Another"
    /// can offer a genuinely different full session.
    private static func strengthRoutines(input: HomeRecommendationInput) -> [HomeStrengthRoutine] {
        let completed = Dictionary(uniqueKeysWithValues: input.weeklySetsByMuscle.map {
            ($0.key.rawValue, $0.value)
        })
        let preferred = input.preferredWorkoutStyle == .personalized
            ? .fitness : input.preferredWorkoutStyle
        var excluded = Set<String>()
        var routines: [HomeStrengthRoutine] = []
        for _ in 0..<2 {
            let suggestionInput = SuggestedWorkoutInput(
                completedSetsByMuscle: completed,
                candidates: routineCandidates,
                recentlyCompletedCandidateIDs: excluded,
                trackedGroups: input.trackedMuscles,
                preferredSetsPerExercise: input.preferredSetsPerExercise,
                trainingGoal: input.trainingGoal,
                preferredStyle: preferred)
            let option = SuggestedWorkoutGenerator.generatePersonalized(input: suggestionInput)
            guard option.isLaunchable, !option.plan.items.isEmpty else { break }
            let routine = HomeStrengthRoutine(
                plan: option.plan,
                plannedSetTotal: option.plannedSetTotal,
                style: option.style)
            if routine.exerciseCount >= 4,
               !routines.contains(where: { $0.exerciseNames == routine.exerciseNames }) {
                routines.append(routine)
            }
            excluded.formUnion(option.exercises.map(\.candidateID))
            if option.exercises.isEmpty { break }
        }
        return routines
    }

    /// Builds the starter candidate projection during background store
    /// preparation. Without this the first recommendation's lazy static paid
    /// the full catalog map while the Home card was waiting to render.
    public static func prewarm() {
        _ = routineCandidates
    }

    private static let routineCandidates: [SuggestedExerciseCandidate] =
        ExerciseLibrary.starter.map { SuggestedExerciseCandidate(template: $0) }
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
