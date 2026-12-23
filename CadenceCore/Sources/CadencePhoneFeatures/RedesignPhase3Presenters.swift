import CadenceFeatures
import Foundation
import CadenceCore
import CadenceWorkoutFeatures

// MARK: - Today hero (SPEC §4.1)

public struct TodayHeroDisplay: Equatable, Sendable {
    public let eyebrow: String
    public let title: String
    public let detail: String?
    public let rationale: String?
    public let showsWhy: Bool
    public let actionTitle: String
    public let actionSymbol: String
    public let showsAction: Bool

    public init(eyebrow: String, title: String, detail: String?,
                rationale: String?, showsWhy: Bool,
                actionTitle: String, actionSymbol: String,
                showsAction: Bool) {
        self.eyebrow = eyebrow
        self.title = title
        self.detail = detail
        self.rationale = rationale
        self.showsWhy = showsWhy
        self.actionTitle = actionTitle
        self.actionSymbol = actionSymbol
        self.showsAction = showsAction
    }
}

/// Maps the existing settled `HomeCoachPresentation` to the redesigned Today
/// hero. No new recommendation engine or data is introduced: the hero reads the
/// same preview, rationale, route and action the card already owned.
public enum RedesignTodayHeroPresenter {
    public static func make(presentation: HomeCoachPresentation,
                            coachSaysEnabled: Bool) -> TodayHeroDisplay {
        let preview = presentation.preview
        let isLoading = presentation.intent == .loading
        let title = preview?.title ?? (isLoading ? "" : presentation.actionTitle)
        let detail = preview?.summary
        let rationale: String? = {
            guard coachSaysEnabled, !isLoading else { return nil }
            let text = (preview?.rationale ?? presentation.message)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : text
        }()
        let showsWhy = coachSaysEnabled && !isLoading
        let startsRecommendation: Bool = {
            guard presentation.intent == .suggestion,
                  let route = presentation.mainRoute else { return false }
            if case .recommendation(_) = route { return true }
            return false
        }()
        let actionTitle: String
        if startsRecommendation || presentation.intent == .scheduled {
            actionTitle = String(localized: "Start", bundle: FeatureLocalization.bundle)
        } else {
            actionTitle = presentation.actionTitle
        }
        let actionSymbol = preview?.actionSymbol ?? "play.fill"
        // Browse routines lives in Today's overflow menu; the hero never
        // carries it as a competing body action.
        let showsAction = !isLoading && !actionTitle.isEmpty
            && presentation.mainRoute != nil
            && presentation.mainRoute != .browseRoutines
        return TodayHeroDisplay(
            eyebrow: String(localized: "Up next", bundle: FeatureLocalization.bundle),
            title: title,
            detail: detail,
            rationale: rationale,
            showsWhy: showsWhy,
            actionTitle: actionTitle,
            actionSymbol: actionSymbol,
            showsAction: showsAction)
    }
}

// MARK: - This week (SPEC §4.2)

public struct RedesignWeekDisplay: Equatable, Sendable {
    public let display: WeeklyIntentDisplay
    public let legendRows: [ThisWeekLegendRow]
    public let muscleBalanceText: String?

    public init(display: WeeklyIntentDisplay,
                legendRows: [ThisWeekLegendRow],
                muscleBalanceText: String?) {
        self.display = display
        self.legendRows = legendRows
        self.muscleBalanceText = muscleBalanceText
    }
}

public enum RedesignWeekPresenter {
    public static func make(strength: HomeDashboardState.Progress,
                            cardio: HomeDashboardState.Progress,
                            yoga: HomeDashboardState.Progress,
                            rows: [HomeDashboardState.VolumeRow],
                            setsPerMuscleGoal: Int) -> RedesignWeekDisplay {
        let display = WeeklyIntentPresenter.make(strength: strength,
                                                  cardio: cardio,
                                                  yoga: yoga)
        return RedesignWeekDisplay(
            display: display,
            legendRows: ThisWeekCompactPresentation.rows(from: display),
            muscleBalanceText: muscleBalanceText(rows: rows,
                                                 setsPerMuscleGoal: setsPerMuscleGoal))
    }

    /// Names the tracked group furthest from its weekly set goal. Reuses the
    /// same "behind" wording the Add-exercise sheet already uses for a gap.
    public static func muscleBalanceText(rows: [HomeDashboardState.VolumeRow],
                                         setsPerMuscleGoal: Int) -> String? {
        let goal = Double(max(1, setsPerMuscleGoal))
        let behind = rows.filter { $0.isTracked && $0.sets < goal }
            .sorted { lhs, rhs in
                if lhs.sets != rhs.sets { return lhs.sets < rhs.sets }
                return MuscleGroup.canonicalIndex(lhs.group)
                    < MuscleGroup.canonicalIndex(rhs.group)
            }
        guard let first = behind.first else { return nil }
        return String(localized: "\(first.displayName) is behind",
                      bundle: FeatureLocalization.bundle)
    }
}

// MARK: - Why this workout (SPEC §4.3)

public struct RedesignWhyDisplay: Equatable, Sendable {
    public let title: String?
    public let lines: [String]
    public let citationIDs: [String]
    public let actionTitle: String

    public init(title: String?, lines: [String], citationIDs: [String],
                actionTitle: String) {
        self.title = title
        self.lines = lines
        self.citationIDs = citationIDs
        self.actionTitle = actionTitle
    }
}

public enum RedesignWhyPresenter {
    private static let maximumLines = 3

    public static func make(presentation: HomeCoachPresentation,
                            rationale: SuggestedWorkoutRationale?,
                            workoutTitle: String?) -> RedesignWhyDisplay {
        let trimmedTitle = workoutTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = (trimmedTitle?.isEmpty == false)
            ? trimmedTitle
            : presentation.preview?.title
        return RedesignWhyDisplay(
            title: title,
            lines: lines(presentation: presentation, rationale: rationale),
            citationIDs: citationIDs(presentation: presentation),
            actionTitle: RedesignTodayHeroPresenter.make(presentation: presentation,
                                                 coachSaysEnabled: true).actionTitle)
    }

    public static func lines(presentation: HomeCoachPresentation,
                             rationale: SuggestedWorkoutRationale?) -> [String] {
        var result: [String] = []
        func append(_ raw: String?) {
            guard result.count < maximumLines,
                  let raw else { return }
            let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, !result.contains(text) else { return }
            result.append(text)
        }
        append(rationale?.whyWorkout)
        append(presentation.preview?.rationale)
        append(presentation.message)
        for detail in presentation.whyDetails { append(detail) }
        if let evidence = presentation.preview?.evidence {
            for line in evidence { append(line) }
        }
        return result
    }

    /// Resolves the existing evidence pool that matches the shown preview.
    /// Every id is a registry citation so the Sources row can always open
    /// `CoachSourcesView` and `CitationDetailView`.
    public static func citationIDs(presentation: HomeCoachPresentation) -> [String] {
        guard let detail = presentation.preview?.detail else {
            return CitationRegistry.strengthVolumePool.citationIds
        }
        switch detail {
        case .strength:
            return suggestedWorkoutCitationIDs
        case .cardio, .boxing:
            return CitationRegistry.aerobicBasePool.citationIds
        case .yoga:
            return CitationRegistry.flexibilityROMPool.citationIds
        case .goalAchieved, .status:
            return CitationRegistry.strengthVolumePool.citationIds
        }
    }
}

// MARK: - Strength start (SPEC §4.4)

/// A scheduled strength workout today, resolved by Home from the existing
/// scheduled-workout snapshot. The presenter only formats and validates it.
public struct StrengthStartScheduledWorkout: Equatable, Sendable {
    public let recordID: UUID
    public let occurrenceDayKey: String
    public let title: String
    public let plan: EditablePlan

    public init(recordID: UUID, occurrenceDayKey: String,
                title: String, plan: EditablePlan) {
        self.recordID = recordID
        self.occurrenceDayKey = occurrenceDayKey
        self.title = title
        self.plan = plan
    }
}

/// TODAY'S WORKOUT hero on Strength start (SPEC §4.4 `Empty`). It carries the
/// same complete multi-exercise plan the Today hero points at, never a
/// synthetic single-exercise session.
public struct StrengthStartTodayWorkout: Equatable, Sendable {
    public let title: String
    public let detail: String
    public let plan: EditablePlan
    public let scheduledRecordID: UUID?
    public let occurrenceDayKey: String

    public init(title: String, detail: String, plan: EditablePlan,
                scheduledRecordID: UUID?, occurrenceDayKey: String) {
        self.title = title
        self.detail = detail
        self.plan = plan
        self.scheduledRecordID = scheduledRecordID
        self.occurrenceDayKey = occurrenceDayKey
    }
}

public enum RedesignStrengthStartPresenter {
    /// Resolves the same workout the Today hero would offer when it is a
    /// strength workout: a scheduled strength occurrence first, otherwise the
    /// settled Coach recommendation. Returns nil when today is cardio/yoga,
    /// loading, or not a multi-exercise strength plan so the hero hides.
    public static func todayWorkout(presentation: HomeCoachPresentation,
                                    scheduledStrength: StrengthStartScheduledWorkout?,
                                    unit: MeasurementUnitPreference,
                                    warmupMinutes: Int,
                                    cooldownMinutes: Int)
        -> StrengthStartTodayWorkout? {
        if presentation.intent == .scheduled,
           case .scheduledOccurrence? = presentation.mainRoute,
           let scheduledStrength {
            let title = scheduledStrength.title
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return make(title: title.isEmpty
                            ? (presentation.preview?.title ?? String(localized: "Workout"))
                            : title,
                        plan: scheduledStrength.plan,
                        scheduledRecordID: scheduledStrength.recordID,
                        occurrenceDayKey: scheduledStrength.occurrenceDayKey)
        }
        if presentation.intent == .suggestion,
           case .recommendation(let recommendation)? = presentation.mainRoute,
           case .strength(let routine) = recommendation.choice {
            let plan = EditablePlan.from(plan: routine.plan, ladder: nil,
                                         unit: unit,
                                         warmupMinutes: warmupMinutes,
                                         cooldownMinutes: cooldownMinutes)
            return make(title: presentation.preview?.title ?? routine.title,
                        plan: plan, scheduledRecordID: nil, occurrenceDayKey: "")
        }
        return nil
    }

    private static func make(title: String,
                             plan: EditablePlan,
                             scheduledRecordID: UUID?,
                             occurrenceDayKey: String) -> StrengthStartTodayWorkout? {
        // Strength is a workout (a plan with several exercises), never a
        // single-exercise start (SPEC §4.4 / §5 rule 0).
        guard plan.exercises.count > 1 else { return nil }
        let exerciseCount = plan.exercises.count
        let totalSets = plan.exercises.reduce(0) { $0 + $1.sets.count }
        let exerciseText = String(localized: "\(exerciseCount) exercises",
                                  bundle: FeatureLocalization.bundle)
        let setText = String(localized: "\(totalSets) sets",
                             bundle: FeatureLocalization.bundle)
        return StrengthStartTodayWorkout(
            title: title,
            detail: "\(exerciseText) · \(setText)",
            plan: plan,
            scheduledRecordID: scheduledRecordID,
            occurrenceDayKey: occurrenceDayKey)
    }
}

// MARK: - History (SPEC §4.7)

public struct RedesignHistoryRow: Equatable, Sendable, Identifiable {
    public let id: UUID
    public let title: String
    public let dateLabel: String
    public let isStrength: Bool
    public let isDeleted: Bool

    public init(id: UUID, title: String, dateLabel: String,
                isStrength: Bool, isDeleted: Bool) {
        self.id = id
        self.title = title
        self.dateLabel = dateLabel
        self.isStrength = isStrength
        self.isDeleted = isDeleted
    }
}

public enum RedesignHistoryPresenter {
    public static func rows(from entries: [TodayActivityPresenter.Entry])
        -> [RedesignHistoryRow] {
        entries.map(row(for:))
    }

    public static func row(for entry: TodayActivityPresenter.Entry)
        -> RedesignHistoryRow {
        RedesignHistoryRow(
            id: entry.id,
            title: entry.title,
            dateLabel: dateLabel(for: entry.occurredAt),
            isStrength: entry.kind == .strength,
            isDeleted: entry.isDeleted)
    }

    public static func dateLabel(for date: Date,
                                 calendar: Calendar = .current) -> String {
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        style.calendar = calendar
        style.locale = .current
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }
}
