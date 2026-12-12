import Foundation

// MARK: - Weekday (calendar-safe, not array-offset–based)

public enum Weekday: Int, Codable, Sendable, CaseIterable, Hashable {
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7

    public var displayName: String {
        switch self {
        case .sunday: return {
            #if os(Linux)
            "Sun"
            #else
            String(localized: "Sun", bundle: .module)
            #endif
        }()
        case .monday: return {
            #if os(Linux)
            "Mon"
            #else
            String(localized: "Mon", bundle: .module)
            #endif
        }()
        case .tuesday: return {
            #if os(Linux)
            "Tue"
            #else
            String(localized: "Tue", bundle: .module)
            #endif
        }()
        case .wednesday: return {
            #if os(Linux)
            "Wed"
            #else
            String(localized: "Wed", bundle: .module)
            #endif
        }()
        case .thursday: return {
            #if os(Linux)
            "Thu"
            #else
            String(localized: "Thu", bundle: .module)
            #endif
        }()
        case .friday: return {
            #if os(Linux)
            "Fri"
            #else
            String(localized: "Fri", bundle: .module)
            #endif
        }()
        case .saturday: return {
            #if os(Linux)
            "Sat"
            #else
            String(localized: "Sat", bundle: .module)
            #endif
        }()
        }
    }

    public init?(from date: Date, calendar: Calendar = .current) {
        let wd = calendar.component(.weekday, from: date)
        self.init(rawValue: wd)
    }
}

// MARK: - RestPreference

public enum RestPreference: Codable, Sendable, Equatable {
    case fixed(days: Set<Weekday>)
    case rolling(everyNDays: Int)

    public var displayName: String {
        switch self {
        case .fixed(let days):
            if days.isEmpty { return {
                #if os(Linux)
                "None"
                #else
                String(localized: "None", bundle: .module)
                #endif
            }() }
            return days.sorted(by: { $0.rawValue < $1.rawValue }).map(\.displayName).joined(separator: ", ")
        case .rolling(let n):
            return {
                #if os(Linux)
                "Every \(n) days"
                #else
                String(localized: "Every \(n) days", bundle: .module)
                #endif
            }()
        }
    }

    public static let defaultRolling = RestPreference.rolling(everyNDays: 3)
}

// MARK: - SameDayCardioTiming

public enum SameDayCardioTiming: String, Codable, Sendable, CaseIterable {
    case afterStrength
    case separateLater
}

// MARK: - CoachSchedulePreferences

public struct CoachSchedulePreferences: Codable, Equatable, Sendable {
    public var restPreference: RestPreference
    /// Retired setting: strength and cardio are always both suggested, so this
    /// is always true regardless of init arguments or stored data.
    public var allowsTwoADays: Bool
    public var sameDayCardioTiming: SameDayCardioTiming
    public var dailyStepTarget: Int
    public var desiredSetsPerExercise: Int
    /// The muscle groups the coach programs toward and Home always shows a row
    /// for. Defaults to the complete DB++ muscle ontology; users can customize it.
    public var trackedMuscleGroups: Set<MuscleGroup>
    /// Credited weekly sets per targeted muscle group. The default 12 matches
    /// the productive upper band the app has always shown.
    public var weeklySetsPerMuscleGoal: Int
    /// Weekly moderate-intensity cardio goal. A vigorous minute counts double,
    /// so the default 300 moderate minutes is equivalent to 150 vigorous.
    public var weeklyModerateCardioGoalMinutes: Int
    /// Weekly vigorous-intensity cardio goal, shown beside (and kept equivalent
    /// to) the moderate goal.
    public var weeklyVigorousCardioGoalMinutes: Int
    /// Weekly yoga minutes. Yoga is its own activity family: it never counts
    /// toward the strength or cardio rings.
    public var weeklyYogaGoalMinutes: Int

    // Store a migration marker so an older explicit set is upgraded once without
    // repeatedly changing a current user's intentional custom selection.
    private static let trackedMuscleGroupsVersion = 3
    private static let groupsAddedInTrackedMuscleGroupsVersion2: Set<MuscleGroup> = [
        .abductors, .adductors, .lowerBack
    ]

    private static let groupsAddedInTrackedMuscleGroupsVersion3: Set<MuscleGroup> = [
        .hipFlexors, .tibialis, .neck, .rotatorCuff
    ]

    private enum CodingKeys: String, CodingKey {
        case restPreference
        case allowsTwoADays, sameDayCardioTiming, dailyStepTarget
        case excludedCoverageParts, desiredSetsPerExercise
        case trackedMuscleGroups, trackedMuscleGroupsVersion
        case weeklySetsPerMuscleGoal
        case weeklyModerateCardioGoalMinutes, weeklyVigorousCardioGoalMinutes
        case weeklyYogaGoalMinutes
    }

    public static let `default` = CoachSchedulePreferences(
        restPreference: .defaultRolling,
        allowsTwoADays: true,
        sameDayCardioTiming: .afterStrength,
        desiredSetsPerExercise: 3,
        trackedMuscleGroups: MuscleGroup.defaultTracked,
        weeklySetsPerMuscleGoal: 12,
        weeklyModerateCardioGoalMinutes: 300,
        weeklyVigorousCardioGoalMinutes: 150,
        weeklyYogaGoalMinutes: 150)

    public init(restPreference: RestPreference = .defaultRolling,
                allowsTwoADays: Bool = false,
                sameDayCardioTiming: SameDayCardioTiming = .afterStrength,
                dailyStepTarget: Int = 8_000,
                desiredSetsPerExercise: Int = 3,
                trackedMuscleGroups: Set<MuscleGroup> = MuscleGroup.defaultTracked,
                weeklySetsPerMuscleGoal: Int = 12,
                weeklyModerateCardioGoalMinutes: Int = 300,
                weeklyVigorousCardioGoalMinutes: Int = 150,
                weeklyYogaGoalMinutes: Int = 150) {
        self.restPreference = restPreference
        self.allowsTwoADays = true
        self.sameDayCardioTiming = sameDayCardioTiming
        self.dailyStepTarget = min(20_000, max(2_000, dailyStepTarget))
        self.desiredSetsPerExercise = Self.clampDesiredSets(desiredSetsPerExercise)
        self.trackedMuscleGroups = trackedMuscleGroups.isEmpty
            ? MuscleGroup.defaultTracked : trackedMuscleGroups
        self.weeklySetsPerMuscleGoal = Self.clampMuscleSetGoal(weeklySetsPerMuscleGoal)
        self.weeklyModerateCardioGoalMinutes = Self.clampCardioGoal(
            weeklyModerateCardioGoalMinutes, range: 30...900)
        self.weeklyVigorousCardioGoalMinutes = Self.clampCardioGoal(
            weeklyVigorousCardioGoalMinutes, range: 15...450)
        self.weeklyYogaGoalMinutes = Self.clampCardioGoal(
            weeklyYogaGoalMinutes, range: 30...600)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        restPreference = try c.decodeIfPresent(RestPreference.self, forKey: .restPreference) ?? .defaultRolling
        allowsTwoADays = true
        sameDayCardioTiming = try c.decodeIfPresent(SameDayCardioTiming.self, forKey: .sameDayCardioTiming) ?? .afterStrength
        dailyStepTarget = min(20_000, max(2_000, try c.decodeIfPresent(Int.self, forKey: .dailyStepTarget) ?? 8_000))
        weeklySetsPerMuscleGoal = Self.clampMuscleSetGoal(
            try c.decodeIfPresent(Int.self, forKey: .weeklySetsPerMuscleGoal) ?? 12)
        weeklyModerateCardioGoalMinutes = Self.clampCardioGoal(
            try c.decodeIfPresent(Int.self, forKey: .weeklyModerateCardioGoalMinutes) ?? 300,
            range: 30...900)
        weeklyVigorousCardioGoalMinutes = Self.clampCardioGoal(
            try c.decodeIfPresent(Int.self, forKey: .weeklyVigorousCardioGoalMinutes) ?? 150,
            range: 15...450)
        weeklyYogaGoalMinutes = Self.clampCardioGoal(
            try c.decodeIfPresent(Int.self, forKey: .weeklyYogaGoalMinutes) ?? 150,
            range: 30...600)
        // Pre-DB++ stores keyed coverage opt-outs by the retired 8-case `BodyPart`.
        // `BodyPart` is gone, so decode those as raw strings and fold them into the
        // tracked set below — an old store must not silently start coaching a group
        // the user had switched off.
        let excludedCoverageParts = try c.decodeIfPresent(Set<String>.self, forKey: .excludedCoverageParts) ?? []
        let storedTrackedMuscleGroupsVersion = try c.decodeIfPresent(
            Int.self, forKey: .trackedMuscleGroupsVersion
        ) ?? 1
        desiredSetsPerExercise = Self.clampDesiredSets(
            try c.decodeIfPresent(Int.self, forKey: .desiredSetsPerExercise) ?? 3
        )
        // Carry a pre-DB++ user's coverage opt-outs across: every group belonging
        // to an excluded body part drops out of the tracked set.
        if let stored = try c.decodeIfPresent(Set<MuscleGroup>.self, forKey: .trackedMuscleGroups),
           !stored.isEmpty {
            var migrated = stored
            if storedTrackedMuscleGroupsVersion < 2 {
                migrated.formUnion(Self.groupsAddedInTrackedMuscleGroupsVersion2)
            }
            if storedTrackedMuscleGroupsVersion < 3 {
                migrated.formUnion(Self.groupsAddedInTrackedMuscleGroupsVersion3)
            }
            trackedMuscleGroups = Self.applyingLegacyCoverageExclusions(
                to: migrated,
                excludedCoverageParts: excludedCoverageParts
            )
        } else if excludedCoverageParts.isEmpty {
            trackedMuscleGroups = MuscleGroup.defaultTracked
        } else {
            trackedMuscleGroups = Self.applyingLegacyCoverageExclusions(
                to: MuscleGroup.defaultTracked,
                excludedCoverageParts: excludedCoverageParts
            )
        }
    }

    /// `excludedCoverageParts` is decode-only: it is a pre-DB++ key folded into
    /// `trackedMuscleGroups` on read, and writing it back would resurrect a
    /// vocabulary the app no longer has.
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(restPreference, forKey: .restPreference)
        try c.encode(allowsTwoADays, forKey: .allowsTwoADays)
        try c.encode(sameDayCardioTiming, forKey: .sameDayCardioTiming)
        try c.encode(dailyStepTarget, forKey: .dailyStepTarget)
        try c.encode(desiredSetsPerExercise, forKey: .desiredSetsPerExercise)
        try c.encode(trackedMuscleGroups, forKey: .trackedMuscleGroups)
        try c.encode(Self.trackedMuscleGroupsVersion, forKey: .trackedMuscleGroupsVersion)
        try c.encode(weeklySetsPerMuscleGoal, forKey: .weeklySetsPerMuscleGoal)
        try c.encode(weeklyModerateCardioGoalMinutes, forKey: .weeklyModerateCardioGoalMinutes)
        try c.encode(weeklyVigorousCardioGoalMinutes, forKey: .weeklyVigorousCardioGoalMinutes)
        try c.encode(weeklyYogaGoalMinutes, forKey: .weeklyYogaGoalMinutes)
    }

    /// The number of muscle groups that carry a weekly target. Every tracked
    /// group counts; an empty set still gets a one-group target so rings and
    /// division stay meaningful.
    public var weeklyMuscleCountTarget: Int {
        max(1, trackedMuscleGroups.count)
    }

    /// The total credited-set target shown on Home/Watch.
    public var weeklyStrengthTarget: Double {
        Double(weeklyMuscleCountTarget) * Double(weeklySetsPerMuscleGoal)
    }

    /// The weekly cardio ring target in moderate-equivalent minutes.
    public var weeklyCardioTargetMinutes: Double {
        Double(weeklyModerateCardioGoalMinutes)
    }

    /// The weekly yoga ring target in practice minutes.
    public var weeklyYogaTargetMinutes: Double {
        Double(weeklyYogaGoalMinutes)
    }

    /// A muscle counts as "at target" once it reaches the user's set goal.
    public func isAtWeeklyMuscleTarget(sets: Double) -> Bool {
        sets >= Double(weeklySetsPerMuscleGoal)
    }

    private static func applyingLegacyCoverageExclusions(
        to groups: Set<MuscleGroup>,
        excludedCoverageParts: Set<String>
    ) -> Set<MuscleGroup> {
        guard !excludedCoverageParts.isEmpty else { return groups }
        let excluded = Set(excludedCoverageParts.map { $0.lowercased() })
        return groups.filter { group in
            guard let part = Self.retiredBodyPart(forGroup: group) else { return true }
            return !excluded.contains(part)
        }
    }

    /// The retired `BodyPart` a group used to roll up into, as its raw string.
    /// Read-only decode compatibility for stores written before the DB++ migration;
    /// nothing else may depend on this coarse grouping. `forearms` had no coarse
    /// bucket and deliberately returns nil, exactly as before.
    private static func retiredBodyPart(forGroup group: MuscleGroup) -> String? {
        switch group {
        case .chest: return "chest"
        case .lats, .middleBack, .lowerBack, .traps, .neck: return "back"
        case .shoulders, .rotatorCuff: return "shoulders"
        case .biceps: return "biceps"
        case .triceps: return "triceps"
        case .calves, .tibialis: return "calves"
        case .abdominals: return "abs"
        case .quadriceps, .hamstrings, .glutes, .adductors, .abductors, .hipFlexors:
            return "legs"
        case .forearms: return nil
        }
    }

    // MARK: Constrained setters for use in UI

    public func withRestPreference(_ r: RestPreference) -> CoachSchedulePreferences {
        var copy = self
        copy.restPreference = r
        return copy
    }

    public func withTwoADays(_ allowed: Bool) -> CoachSchedulePreferences {
        var copy = self
        copy.allowsTwoADays = true
        return copy
    }

    public func withSameDayCardioTiming(_ t: SameDayCardioTiming) -> CoachSchedulePreferences {
        var copy = self
        copy.sameDayCardioTiming = t
        return copy
    }

    public func withDailyStepTarget(_ target: Int) -> CoachSchedulePreferences {
        var copy = self
        copy.dailyStepTarget = min(20_000, max(2_000, target))
        return copy
    }

    public func withDesiredSetsPerExercise(_ sets: Int) -> CoachSchedulePreferences {
        var copy = self
        copy.desiredSetsPerExercise = Self.clampDesiredSets(sets)
        return copy
    }

    private static func clampDesiredSets(_ sets: Int) -> Int {
        min(4, max(3, sets))
    }

    private static func clampMuscleSetGoal(_ sets: Int) -> Int {
        min(30, max(1, sets))
    }

    private static func clampCardioGoal(_ minutes: Int, range: ClosedRange<Int>) -> Int {
        min(range.upperBound, max(range.lowerBound, minutes))
    }
}
