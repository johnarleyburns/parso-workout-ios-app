import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import Foundation

// MARK: - Calendar (SPEC §4.10)

public enum RedesignCalendarActivity: String, CaseIterable, Sendable, Hashable {
    case strength, cardio, yoga, other
}

public struct RedesignCalendarAgendaRow: Equatable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let durationText: String
    public let activity: RedesignCalendarActivity
    public let isRepeating: Bool

    public init(id: String, title: String, durationText: String,
                activity: RedesignCalendarActivity, isRepeating: Bool) {
        self.id = id
        self.title = title
        self.durationText = durationText
        self.activity = activity
        self.isRepeating = isRepeating
    }
}

public enum RedesignCalendarPresenter {
    public static func activity(for occurrence: ScheduledWorkoutOccurrence)
        -> RedesignCalendarActivity {
        switch occurrence.routineReference?.kind {
        case .strengthBuiltIn, .strengthCustom: return .strength
        case .yogaBuiltIn, .yogaCustom: return .yoga
        case .cardio, .personalized, .interval: return .cardio
        case nil: return .other
        }
    }

    /// Unique activity markers in the mockup's fixed color order.
    public static func activities(for occurrences: [ScheduledWorkoutOccurrence])
        -> [RedesignCalendarActivity] {
        let present = Set(occurrences.map(activity(for:)))
        return [.strength, .cardio, .yoga, .other].filter { present.contains($0) }
    }

    public static func agendaRow(for occurrence: ScheduledWorkoutOccurrence)
        -> RedesignCalendarAgendaRow {
        RedesignCalendarAgendaRow(
            id: occurrence.id,
            title: occurrence.title,
            durationText: durationText(minutes: occurrence.durationMinutes),
            activity: activity(for: occurrence),
            isRepeating: occurrence.isRepeating)
    }

    public static func agendaRows(for occurrences: [ScheduledWorkoutOccurrence])
        -> [RedesignCalendarAgendaRow] {
        occurrences.map(agendaRow(for:))
    }

    public static func durationText(minutes: Int) -> String {
        let value = max(1, minutes)
        return String(localized: "\(value) min", bundle: FeatureLocalization.bundle)
    }

    public static func dayHeader(for date: Date,
                                 calendar: Calendar = .current,
                                 locale: Locale = .current) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day()
        style.calendar = calendar
        style.locale = locale
        style.timeZone = calendar.timeZone
        return date.formatted(style).uppercased(with: locale)
    }
}

// MARK: - Schedule (SPEC §4.10)

public enum RedesignScheduleKind: String, CaseIterable, Identifiable, Sendable, Hashable {
    case strength, yoga, cardio

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .strength:
            return String(localized: "Strength", bundle: FeatureLocalization.bundle)
        case .yoga:
            return String(localized: "Yoga", bundle: FeatureLocalization.bundle)
        case .cardio:
            return String(localized: "Cardio", bundle: FeatureLocalization.bundle)
        }
    }
}

public struct RedesignScheduleChoice: Equatable, Sendable, Identifiable {
    public let id: String
    public let kind: RedesignScheduleKind
    public let title: String
    public let payloadData: Data
    public let payloadVersion: Int
    public let defaultDurationMinutes: Int
    public let hasDurationEstimate: Bool

    public init(id: String, kind: RedesignScheduleKind, title: String,
                payloadData: Data, payloadVersion: Int,
                defaultDurationMinutes: Int, hasDurationEstimate: Bool) {
        self.id = id
        self.kind = kind
        self.title = title
        self.payloadData = payloadData
        self.payloadVersion = payloadVersion
        self.defaultDurationMinutes = defaultDurationMinutes
        self.hasDurationEstimate = hasDurationEstimate
    }
}

public enum RedesignSchedulePresenter {
    public static let kinds = RedesignScheduleKind.allCases

    public static func repeatSummary(isRepeating: Bool, weekdays: Set<Int>) -> String {
        guard isRepeating, !weekdays.isEmpty else {
            return String(localized: "Never", bundle: FeatureLocalization.bundle)
        }
        return ScheduleWeekday.encode(weekdays)
    }

    public static func dateSummary(_ date: Date,
                                   calendar: Calendar = .current,
                                   locale: Locale = .current) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day()
        style.calendar = calendar
        style.locale = locale
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }

    /// Builds the frozen schedule payload and duration default for a strength
    /// routine using the same conversion as its detail page.
    public static func strengthChoice(plan: WorkoutPlan,
                                      unit: MeasurementUnitPreference,
                                      warmupMinutes: Int,
                                      cooldownMinutes: Int) -> RedesignScheduleChoice? {
        let editable = EditablePlan.from(plan: plan, ladder: plan.repLadder,
                                         unit: unit,
                                         warmupMinutes: warmupMinutes,
                                         cooldownMinutes: cooldownMinutes)
        let customRoutineID: UUID? = {
            guard plan.id.hasPrefix(CustomRoutineFactory.planIDPrefix) else { return nil }
            return UUID(uuidString: String(plan.id.dropFirst(CustomRoutineFactory.planIDPrefix.count)))
        }()
        guard let payload = try? ScheduledWorkoutStore.encode(
            editable, customRoutineID: customRoutineID) else { return nil }
        let estimate = WorkoutDurationEstimator.estimate(
            plan: editable, workSecondsSamples: [])?.minutes
        return RedesignScheduleChoice(
            id: "strength:\(plan.id)",
            kind: .strength,
            title: plan.name,
            payloadData: payload,
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            defaultDurationMinutes: ScheduledWorkoutDefaults.minutes(estimate: estimate),
            hasDurationEstimate: estimate != nil)
    }

    public static func yogaChoice(plan: YogaRoutinePlan) -> RedesignScheduleChoice? {
        guard let payload = try? ScheduledWorkoutStore.encode(yogaPlan: plan) else {
            return nil
        }
        let hasEstimate = plan.plannedDurationSeconds > 0
        return RedesignScheduleChoice(
            id: "yoga:\(plan.id)",
            kind: .yoga,
            title: plan.title,
            payloadData: payload,
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            defaultDurationMinutes: ScheduledWorkoutDefaults.yogaMinutes(
                plannedDurationSeconds: plan.plannedDurationSeconds),
            hasDurationEstimate: hasEstimate)
    }

    public static func cardioChoice(type: CardioType,
                                    title: String? = nil,
                                    estimateMinutes: Int? = nil) -> RedesignScheduleChoice? {
        let resolvedTitle = title ?? type.displayName
        guard let payload = try? ScheduledWorkoutStore.encode(
            cardioType: type, title: resolvedTitle) else { return nil }
        return RedesignScheduleChoice(
            id: "cardio:\(type.rawValue):\(resolvedTitle)",
            kind: .cardio,
            title: resolvedTitle,
            payloadData: payload,
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            defaultDurationMinutes: ScheduledWorkoutDefaults.minutes(
                estimate: estimateMinutes),
            hasDurationEstimate: estimateMinutes != nil)
    }
}

// MARK: - Progress (SPEC §4.11)

public enum RedesignProgressSection: String, CaseIterable, Identifiable, Sendable, Hashable {
    case strength, records, consistency, weeklyVolume, muscles, tests

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .strength:
            return String(localized: "Strength", bundle: FeatureLocalization.bundle)
        case .records:
            return String(localized: "Records", bundle: FeatureLocalization.bundle)
        case .consistency:
            return String(localized: "Consistency", bundle: FeatureLocalization.bundle)
        case .weeklyVolume:
            return String(localized: "Weekly volume", bundle: FeatureLocalization.bundle)
        case .muscles:
            return String(localized: "Muscles", bundle: FeatureLocalization.bundle)
        case .tests:
            return String(localized: "Tests", bundle: FeatureLocalization.bundle)
        }
    }

    public var accessibilityIdentifier: String { "progress.row.\(rawValue)" }
}

public struct RedesignProgressSectionRow: Equatable, Sendable, Identifiable {
    public let section: RedesignProgressSection
    public let title: String
    public let value: String?

    public var id: RedesignProgressSection { section }
    public var accessibilityIdentifier: String { section.accessibilityIdentifier }

    public init(section: RedesignProgressSection, title: String, value: String?) {
        self.section = section
        self.title = title
        self.value = value
    }
}

public struct RedesignStrengthHeadline: Equatable, Sendable {
    public let exerciseName: String
    public let valueText: String
    public let unitText: String
    public let deltaText: String?

    public init(exerciseName: String, valueText: String, unitText: String, deltaText: String?) {
        self.exerciseName = exerciseName
        self.valueText = valueText
        self.unitText = unitText
        self.deltaText = deltaText
    }
}

public struct RedesignProgressMuscleRow: Equatable, Sendable, Identifiable {
    public let group: MuscleGroup
    public let title: String
    public let value: String
    public let progress: Double
    public let zone: WeeklySetZone
    public let isBehind: Bool

    public var id: MuscleGroup { group }

    public init(group: MuscleGroup, title: String, value: String,
                progress: Double, zone: WeeklySetZone, isBehind: Bool) {
        self.group = group
        self.title = title
        self.value = value
        self.progress = progress
        self.zone = zone
        self.isBehind = isBehind
    }
}

public enum RedesignProgressPresenter {
    public static let consistencySubtitle =
        String(localized: "Last 5 weeks", bundle: FeatureLocalization.bundle)

    public static func rows(strength: String? = nil,
                            records: String? = nil,
                            consistency: String? = nil,
                            weeklyVolume: String? = nil,
                            muscles: String? = nil,
                            tests: String? = nil) -> [RedesignProgressSectionRow] {
        let values: [RedesignProgressSection: String?] = [
            .strength: strength,
            .records: records,
            .consistency: consistency,
            .weeklyVolume: weeklyVolume,
            .muscles: muscles,
            .tests: tests
        ]
        return RedesignProgressSection.allCases.map { section in
            RedesignProgressSectionRow(section: section,
                                       title: section.title,
                                       value: values[section] ?? nil)
        }
    }

    /// Newest record per exercise, newest first, from the existing PR event
    /// stream. This is presentation ordering only; PR detection is unchanged.
    public static func latestRecords(_ events: [PREvent]) -> [PREvent] {
        var latest: [String: PREvent] = [:]
        for event in events {
            if let current = latest[event.exerciseName],
               current.date > event.date { continue }
            latest[event.exerciseName] = event
        }
        return latest.values.sorted { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date > rhs.date }
            return lhs.exerciseName.localizedCaseInsensitiveCompare(rhs.exerciseName)
                == .orderedAscending
        }
    }

    public static func recordsValue(events: [PREvent], now: Date,
                                    calendar: Calendar = .current) -> String? {
        guard let newest = latestRecords(events).first,
              calendar.isDate(newest.date, inSameDayAs: now) else { return nil }
        return String(localized: "New today", bundle: FeatureLocalization.bundle)
    }

    public static func testsValue(dueForRetest: [AssessmentSummary]) -> String? {
        guard !dueForRetest.isEmpty else { return nil }
        return String(localized: "Re-test due", bundle: FeatureLocalization.bundle)
    }

    /// Filters the already-prepared 12-week series to the selected header range.
    public static func filtered(_ data: StrengthProgressChartData,
                                months: Int,
                                now: Date = Date(),
                                calendar: Calendar = .current) -> StrengthProgressChartData {
        let cutoff = calendar.date(byAdding: .month, value: -max(1, months), to: now) ?? now
        let series = data.series.compactMap { item -> E1RMSeries? in
            let points = item.points.filter { $0.weekStart >= cutoff }
            guard !points.isEmpty else { return nil }
            return E1RMSeries(exercise: item.exercise, points: points)
        }
        return StrengthProgressChartData(series: series,
                                         emptyLifts: data.emptyLifts,
                                         prExercises: data.prExercises)
    }

    public static func strengthHeadline(series: E1RMSeries?,
                                        unit: MeasurementUnitPreference)
        -> RedesignStrengthHeadline? {
        guard let series, !series.points.isEmpty else { return nil }
        let valueText = Format.weightValue(series.current, unit: unit, decimals: 0)
        let deltaText: String? = {
            guard series.points.count >= 2 else { return nil }
            let delta = series.delta
            guard abs(delta) >= 0.05 else {
                return String(localized: "No change in 3 months",
                              bundle: FeatureLocalization.bundle)
            }
            let formatted = Format.weight(abs(delta), unit: unit, decimals: 0)
            if delta > 0 {
                return String(localized: "+\(formatted) in 3 months",
                              bundle: FeatureLocalization.bundle)
            }
            return String(localized: "−\(formatted) in 3 months",
                          bundle: FeatureLocalization.bundle)
        }()
        return RedesignStrengthHeadline(
            exerciseName: series.exercise,
            valueText: valueText,
            unitText: unit.abbreviation,
            deltaText: deltaText)
    }

    public static func volumeStatus(for zone: WeeklySetZone) -> String {
        switch zone {
        case .productive:
            return String(localized: "In range", bundle: FeatureLocalization.bundle)
        case .belowMinimum, .building:
            return String(localized: "Below range", bundle: FeatureLocalization.bundle)
        case .aboveMaximum:
            return String(localized: "Above range", bundle: FeatureLocalization.bundle)
        }
    }

    public static func muscleRows(rows: [HomeDashboardState.VolumeRow],
                                  goal: Int) -> [RedesignProgressMuscleRow] {
        let target = max(1, goal)
        return rows.filter(\.isTracked).map { row in
            RedesignProgressMuscleRow(
                group: row.group,
                title: row.displayName,
                value: "\(Format.sets(row.sets))/\(target)",
                progress: min(1, max(0, row.sets / Double(target))),
                zone: row.zone,
                isBehind: row.sets < Double(target))
        }
    }

    public static func muscleBehindText(rows: [HomeDashboardState.VolumeRow],
                                        goal: Int) -> String? {
        RedesignWeekPresenter.muscleBalanceText(rows: rows, setsPerMuscleGoal: goal)
    }
}

// MARK: - Find (SPEC §4.13)

public struct RedesignFindRow: Equatable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let value: String?

    public init(id: String, title: String, value: String?) {
        self.id = id
        self.title = title
        self.value = value
    }
}

public enum RedesignFindPresenter {
    public static func rows(exerciseCount: Int?, poseCount: Int?,
                            strengthRoutineCount: Int? = nil,
                            yogaRoutineCount: Int? = nil) -> [RedesignFindRow] {
        [
            RedesignFindRow(id: "exercises",
                            title: String(localized: "Exercises",
                                          bundle: FeatureLocalization.bundle),
                            value: exerciseCount.map(String.init)),
            RedesignFindRow(id: "strengthRoutines",
                            title: String(localized: "Strength routines",
                                          bundle: FeatureLocalization.bundle),
                            value: strengthRoutineCount.map(String.init)),
            RedesignFindRow(id: "poses",
                            title: String(localized: "Poses",
                                          bundle: FeatureLocalization.bundle),
                            value: poseCount.map(String.init)),
            RedesignFindRow(id: "yogaRoutines",
                            title: String(localized: "Yoga routines",
                                          bundle: FeatureLocalization.bundle),
                            value: yogaRoutineCount.map(String.init))
        ]
    }

    public static func poseCountText(_ count: Int?) -> String? {
        guard let count else { return nil }
        return String(localized: "\(count) poses", bundle: FeatureLocalization.bundle)
    }
}

// MARK: - Exercise detail (SPEC §4.13)

public struct RedesignExerciseMusclePills: Equatable, Sendable {
    public let main: [String]
    public let helping: [String]

    public init(main: [String], helping: [String]) {
        self.main = main
        self.helping = helping
    }
}

public enum RedesignExerciseDetailPresenter {
    public static func musclePills(direct: [MuscleGroup],
                                   indirect: [MuscleGroup]) -> RedesignExerciseMusclePills {
        let directSorted = MuscleGroup.sorted(Array(Set(direct)))
        let helping = MuscleGroup.sorted(Array(Set(indirect).subtracting(Set(direct))))
        return RedesignExerciseMusclePills(
            main: directSorted.map(\.displayName),
            helping: helping.map(\.displayName))
    }

    public static func historyValue(latestDate: Date?,
                                    calendar: Calendar = .current,
                                    locale: Locale = .current) -> String {
        guard let latestDate else {
            return String(localized: "Never", bundle: FeatureLocalization.bundle)
        }
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        style.calendar = calendar
        style.locale = locale
        style.timeZone = calendar.timeZone
        return latestDate.formatted(style)
    }
}

// MARK: - Settings (SPEC §4.14)

public struct RedesignSettingsRow: Equatable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let accessibilityIdentifier: String

    public init(id: String, title: String, accessibilityIdentifier: String) {
        self.id = id
        self.title = title
        self.accessibilityIdentifier = accessibilityIdentifier
    }
}

public enum RedesignSettingsPresenter {
    public static let primaryRows: [RedesignSettingsRow] = [
        .init(id: "weeklyGoals",
              title: String(localized: "Weekly goals", bundle: FeatureLocalization.bundle),
              accessibilityIdentifier: "settings.weeklyGoals"),
        .init(id: "restrictEquipment",
              title: String(localized: "Restrict equipment",
                            bundle: FeatureLocalization.bundle),
              accessibilityIdentifier: "settings.equipmentRestrictions"),
        .init(id: "trainingPartners",
              title: String(localized: "Training partners",
                            bundle: FeatureLocalization.bundle),
              accessibilityIdentifier: "settings.trainingPartners"),
        .init(id: "coachSays",
              title: String(localized: "Coach says", bundle: FeatureLocalization.bundle),
              accessibilityIdentifier: "settings.coachSaysEnabled")
    ]

    public static let advancedRows: [RedesignSettingsRow] = [
        .init(id: "unitsAndEffort",
              title: String(localized: "Units and effort",
                            bundle: FeatureLocalization.bundle),
              accessibilityIdentifier: "settings.unitsAndEffort"),
        .init(id: "platesAndBar",
              title: String(localized: "Plates and bar",
                            bundle: FeatureLocalization.bundle),
              accessibilityIdentifier: "settings.platesAndBar"),
        .init(id: "heartRateSensors",
              title: String(localized: "Heart rate sensors",
                            bundle: FeatureLocalization.bundle),
              accessibilityIdentifier: "settings.heartRateSensors"),
        .init(id: "appleWatchAndHealth",
              title: String(localized: "Apple Watch and Health",
                            bundle: FeatureLocalization.bundle),
              accessibilityIdentifier: "settings.appleWatchAndHealth"),
        .init(id: "backupAndExport",
              title: String(localized: "Backup and export",
                            bundle: FeatureLocalization.bundle),
              accessibilityIdentifier: "settings.backupAndExport"),
        .init(id: "more",
              title: String(localized: "More", bundle: FeatureLocalization.bundle),
              accessibilityIdentifier: "settings.advanced")
    ]

    public static let advancedSectionTitle =
        String(localized: "Advanced", bundle: FeatureLocalization.bundle)

    public static func coachSaysValue(enabled: Bool) -> String {
        enabled
            ? String(localized: "On", bundle: FeatureLocalization.bundle)
            : String(localized: "Off", bundle: FeatureLocalization.bundle)
    }

    public static func unitsSummary(unit: MeasurementUnitPreference,
                                    distanceUnit: DistanceUnitPreference) -> String {
        "\(unit.abbreviation) · \(distanceUnit.abbreviation)"
    }

    public static func moreSummary(prRule: PRRule,
                                   formula: OneRepMaxFormula,
                                   workoutSounds: Bool) -> String {
        _ = prRule
        _ = formula
        _ = workoutSounds
        return String(localized: "PR rule, 1RM, sounds",
                      bundle: FeatureLocalization.bundle)
    }
}
