import CadenceCore
import CadenceFeatures
import Foundation

public enum HomeCoachIntent: String, Equatable, Sendable {
    case liveOrResume
    case loading
    case scheduled
    case justSaved
    case firstUse
    case suggestion
    case browse
}

public struct HomeCoachActiveSession: Equatable, Sendable {
    public let sessionID: UUID?
    public let title: String
    public let isWatchOwned: Bool
    public let setsCount: Int

    public init(sessionID: UUID?, title: String, isWatchOwned: Bool, setsCount: Int) {
        self.sessionID = sessionID
        self.title = title
        self.isWatchOwned = isWatchOwned
        self.setsCount = max(0, setsCount)
    }
}

public enum HomeCoachRoute: Equatable, Sendable {
    case resumeStrength(UUID)
    case openOnWatch
    case scheduledOccurrence(String)
    case workoutSummary(UUID)
    case recommendation(HomeRecommendation)
    case browseRoutines
    case findExercises
    case viewThisWeek
}

public struct HomeCoachSupportingRow: Equatable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let detail: String

    public init(id: String, title: String, detail: String) {
        self.id = id
        self.title = title
        self.detail = detail
    }
}

/// The deterministic key for the Home Coach Says daily cache. It intentionally
/// contains no live seconds; timestamps enter only through rounded displayed
/// values and eligibility booleans.
public struct HomeCoachRefreshContext: Equatable, Sendable {
    public var localDayKey: String
    public var timeBucket: WorkoutTimeOfDay
    public var timeZoneIdentifier: String
    public var localeIdentifier: String
    public var unit: MeasurementUnitPreference
    public var ownerID: String
    public var historyRevision: String
    public var displayedTotals: String
    public var scheduleKey: String
    public var sessionState: String
    public var selectedPlanID: String?
    public var excludedKeys: [String]
    public var weatherEligible: Bool
    public var weatherCondition: String?
    public var displayedTemperature: Int?
    public var hazardReason: String?
    public var consent: Bool

    public init(localDayKey: String, timeBucket: WorkoutTimeOfDay,
                timeZoneIdentifier: String, localeIdentifier: String,
                unit: MeasurementUnitPreference, ownerID: String,
                historyRevision: String, displayedTotals: String,
                scheduleKey: String, sessionState: String,
                selectedPlanID: String?, excludedKeys: [String],
                weatherEligible: Bool, weatherCondition: String?,
                displayedTemperature: Int?, hazardReason: String?,
                consent: Bool) {
        self.localDayKey = localDayKey
        self.timeBucket = timeBucket
        self.timeZoneIdentifier = timeZoneIdentifier
        self.localeIdentifier = localeIdentifier
        self.unit = unit
        self.ownerID = ownerID
        self.historyRevision = historyRevision
        self.displayedTotals = displayedTotals
        self.scheduleKey = scheduleKey
        self.sessionState = sessionState
        self.selectedPlanID = selectedPlanID
        self.excludedKeys = excludedKeys
        self.weatherEligible = weatherEligible
        self.weatherCondition = weatherCondition
        self.displayedTemperature = displayedTemperature
        self.hazardReason = hazardReason
        self.consent = consent
    }

    public var cacheKey: String {
        [
            "day=\(localDayKey)",
            "bucket=\(timeBucket.rawValue)",
            "tz=\(timeZoneIdentifier)",
            "locale=\(localeIdentifier)",
            "unit=\(unit.rawValue)",
            "owner=\(ownerID)",
            "history=\(historyRevision)",
            "totals=\(displayedTotals)",
            "schedule=\(scheduleKey)",
            "session=\(sessionState)",
            "plan=\(selectedPlanID ?? "-")",
            "excluded=\(excludedKeys.sorted().joined(separator: ","))",
            "weatherEligible=\(weatherEligible ? 1 : 0)",
            "condition=\(weatherCondition ?? "-")",
            "temp=\(displayedTemperature.map(String.init) ?? "nil")",
            "hazard=\(hazardReason ?? "-")",
            "consent=\(consent ? 1 : 0)"
        ].joined(separator: "|")
    }
}

public struct HomeCoachPresentationInput: Equatable, Sendable {
    public let now: Date
    public let calendar: Calendar
    public let isHydrating: Bool
    public let activeSession: HomeCoachActiveSession?
    public let scheduledItems: [HomeTodayScheduledItem]
    public let indoorAlternative: HomeRecommendation?
    public let justSavedWorkoutID: UUID?
    public let hasEligibleCompletedHistory: Bool
    public let hasEligiblePlan: Bool
    public let weeklyHistory: HomeWeeklyCoachHistory
    public let recommendation: HomeRecommendation?
    public let weather: WorkoutWeatherSnapshot?
    public let weatherCachedAt: Date?
    public let weatherPreferenceEnabled: Bool
    public let weatherAuthorized: Bool
    public let unit: MeasurementUnitPreference
    public let historyRevision: String
    public let sessionStateKey: String
    public let selectedPlanID: String?
    public let excludedKeys: [String]

    public init(now: Date, calendar: Calendar, isHydrating: Bool,
                activeSession: HomeCoachActiveSession?,
                scheduledItems: [HomeTodayScheduledItem],
                indoorAlternative: HomeRecommendation?,
                justSavedWorkoutID: UUID?,
                hasEligibleCompletedHistory: Bool,
                hasEligiblePlan: Bool,
                weeklyHistory: HomeWeeklyCoachHistory,
                recommendation: HomeRecommendation?,
                weather: WorkoutWeatherSnapshot?,
                weatherCachedAt: Date?,
                weatherPreferenceEnabled: Bool,
                weatherAuthorized: Bool,
                unit: MeasurementUnitPreference,
                historyRevision: String,
                sessionStateKey: String,
                selectedPlanID: String?,
                excludedKeys: [String]) {
        self.now = now
        self.calendar = calendar
        self.isHydrating = isHydrating
        self.activeSession = activeSession
        self.scheduledItems = scheduledItems
        self.indoorAlternative = indoorAlternative
        self.justSavedWorkoutID = justSavedWorkoutID
        self.hasEligibleCompletedHistory = hasEligibleCompletedHistory
        self.hasEligiblePlan = hasEligiblePlan
        self.weeklyHistory = weeklyHistory
        self.recommendation = recommendation
        self.weather = weather
        self.weatherCachedAt = weatherCachedAt
        self.weatherPreferenceEnabled = weatherPreferenceEnabled
        self.weatherAuthorized = weatherAuthorized
        self.unit = unit
        self.historyRevision = historyRevision
        self.sessionStateKey = sessionStateKey
        self.selectedPlanID = selectedPlanID
        self.excludedKeys = excludedKeys
    }
}

public struct HomeCoachPresentation: Equatable, Sendable {
    public let intent: HomeCoachIntent
    public let message: String
    public let actionTitle: String
    public let alternateTitle: String?
    public let mainRoute: HomeCoachRoute?
    public let alternateRoute: HomeCoachRoute?
    public let weather: HomeCoachWeatherDisplay?
    public let supportingRows: [HomeCoachSupportingRow]
    public let whyDetails: [String]
    public let revision: String
    public let dayKey: String
    public let suppressesStarts: Bool

    public var weatherAttributionVisible: Bool { weather != nil }

    public static func make(input: HomeCoachPresentationInput) -> HomeCoachPresentation {
        let calendar = input.calendar
        let dayKey = localDayKey(for: input.now, calendar: calendar)
        let bucket = WorkoutTimeOfDay(date: input.now, calendar: calendar)
        let weather = HomeWeatherEligibility.display(
            snapshot: input.weather,
            cachedAt: input.weatherCachedAt,
            now: input.now,
            preferenceEnabled: input.weatherPreferenceEnabled,
            authorized: input.weatherAuthorized,
            unit: input.unit)
        let scheduleKey = input.scheduledItems.map {
            "\($0.occurrenceID)@\(Int($0.scheduledDate.timeIntervalSince1970))#\($0.status.rawValue)"
        }.joined(separator: ",")
        let revision = revision(dayKey: dayKey, bucket: bucket, weather: weather,
                                weatherEligible: weather != nil,
                                scheduleKey: scheduleKey, input: input)
        let supporting = supportingRows(input: input)

        // Priority 1: any owned, parked, pending recovery or Watch session.
        if let active = input.activeSession {
            let message = historyPhrase(from: input.weeklyHistory)
            return HomeCoachPresentation(
                intent: .liveOrResume,
                message: message,
                actionTitle: active.isWatchOwned ? "Open on Watch" : "Resume",
                alternateTitle: "View this week",
                mainRoute: active.isWatchOwned
                    ? .openOnWatch
                    : active.sessionID.map { .resumeStrength($0) },
                alternateRoute: .viewThisWeek,
                weather: nil,
                supportingRows: supporting,
                whyDetails: whyDetails(input: input, weather: nil),
                revision: revision,
                dayKey: dayKey,
                suppressesStarts: true)
        }

        // Priority 2: dashboard still hydrating.
        if input.isHydrating {
            return HomeCoachPresentation(
                intent: .loading,
                message: String(localized: "Loading your training…",
                                bundle: FeatureLocalization.bundle),
                actionTitle: "",
                alternateTitle: nil,
                mainRoute: nil,
                alternateRoute: nil,
                weather: nil,
                supportingRows: [],
                whyDetails: [],
                revision: revision,
                dayKey: dayKey,
                suppressesStarts: false)
        }

        // Priority 3: an unfinished scheduled item today.
        if let scheduled = featuredScheduledItem(input.scheduledItems) {
            let title = scheduled.title
            let action = String(localized: "Review \(title.lowercased())",
                                bundle: FeatureLocalization.bundle)
            var message = historyPhrase(from: input.weeklyHistory)
            if let weather {
                if weather.isUnsafe {
                    message += " " + String(
                        localized: "It’s \(weather.conditionText.lowercased()) now, so keep the choice indoors if you train earlier. Check again later.",
                        bundle: FeatureLocalization.bundle)
                } else {
                    message += " " + String(
                        localized: "It’s \(weather.conditionText.lowercased()) now. Your \(title.lowercased()) stays at its scheduled time.",
                        bundle: FeatureLocalization.bundle)
                }
            } else {
                message += " " + String(localized: "Your \(title.lowercased()) stays at its scheduled time.",
                                        bundle: FeatureLocalization.bundle)
            }
            var alternateRoute: HomeCoachRoute?
            var alternateTitle: String?
            if let alternative = input.indoorAlternative {
                alternateRoute = .recommendation(alternative)
                alternateTitle = String(localized: "Indoor preview",
                                        bundle: FeatureLocalization.bundle)
            }
            return HomeCoachPresentation(
                intent: .scheduled,
                message: message,
                actionTitle: action,
                alternateTitle: alternateTitle,
                mainRoute: .scheduledOccurrence(scheduled.occurrenceID),
                alternateRoute: alternateRoute,
                weather: weather,
                supportingRows: supporting,
                whyDetails: whyDetails(input: input, weather: weather),
                revision: revision,
                dayKey: dayKey,
                suppressesStarts: false)
        }

        // Priority 4: just persisted a workout with no remaining plan.
        if let saved = input.justSavedWorkoutID {
            let message = historyPhrase(from: input.weeklyHistory)
            return HomeCoachPresentation(
                intent: .justSaved,
                message: message,
                actionTitle: "View summary",
                alternateTitle: "Browse routines",
                mainRoute: .workoutSummary(saved),
                alternateRoute: .browseRoutines,
                weather: nil,
                supportingRows: supporting,
                whyDetails: whyDetails(input: input, weather: nil),
                revision: revision,
                dayKey: dayKey,
                suppressesStarts: false)
        }

        // Priority 5: no eligible completed history and no plan.
        if !input.hasEligibleCompletedHistory && !input.hasEligiblePlan {
            return HomeCoachPresentation(
                intent: .firstUse,
                message: String(localized: "Choose a routine to start, or browse exercises to build your own session.",
                                bundle: FeatureLocalization.bundle),
                actionTitle: "Browse routines",
                alternateTitle: "Find exercises",
                mainRoute: .browseRoutines,
                alternateRoute: .findExercises,
                weather: nil,
                supportingRows: supporting,
                whyDetails: [],
                revision: revision,
                dayKey: dayKey,
                suppressesStarts: false)
        }

        // Priority 6: an available suggestion.
        if let suggestion = resolvedSuggestion(input: input, weather: weather) {
            let action = actionTitle(for: suggestion)
            let message = suggestionMessage(input: input, recommendation: suggestion,
                                            weather: weather, bucket: bucket)
            return HomeCoachPresentation(
                intent: .suggestion,
                message: message,
                actionTitle: action,
                alternateTitle: "Browse routines",
                mainRoute: .recommendation(suggestion),
                alternateRoute: .browseRoutines,
                weather: weather,
                supportingRows: supporting,
                whyDetails: whyDetails(input: input, weather: weather,
                                       recommendation: suggestion),
                revision: revision,
                dayKey: dayKey,
                suppressesStarts: false)
        }

        // Priority 7: no eligible suggestion or unavailable history.
        return HomeCoachPresentation(
            intent: .browse,
            message: historyPhrase(from: input.weeklyHistory) + " " + String(
                localized: "Find an exercise or browse routines when you are ready.",
                bundle: FeatureLocalization.bundle),
            actionTitle: "Find exercises",
            alternateTitle: "Browse routines",
            mainRoute: .findExercises,
            alternateRoute: .browseRoutines,
            weather: nil,
            supportingRows: supporting,
            whyDetails: whyDetails(input: input, weather: nil),
            revision: revision,
            dayKey: dayKey,
            suppressesStarts: false)
    }

    private static func localDayKey(for date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private static func revision(dayKey: String, bucket: WorkoutTimeOfDay,
                                 weather: HomeCoachWeatherDisplay?,
                                 weatherEligible: Bool, scheduleKey: String,
                                 input: HomeCoachPresentationInput) -> String {
        let history = input.weeklyHistory
        let totals = "\(history.thisWeek.strengthSessions)/\(history.thisWeek.cardioSessions)/\(history.thisWeek.yogaSessions)/\(history.thisWeek.trainingDays)"
        let temperature = input.weather?.temperatureCelsius.map {
            Int(($0 * 9 / 5 + 32).rounded()) // canonical Fahrenheit display value
        }
        let context = HomeCoachRefreshContext(
            localDayKey: dayKey,
            timeBucket: bucket,
            timeZoneIdentifier: input.calendar.timeZone.identifier,
            localeIdentifier: Locale.current.identifier,
            unit: input.unit,
            ownerID: "owner",
            historyRevision: input.historyRevision,
            displayedTotals: totals,
            scheduleKey: scheduleKey,
            sessionState: input.sessionStateKey,
            selectedPlanID: input.selectedPlanID,
            excludedKeys: input.excludedKeys,
            weatherEligible: weatherEligible,
            weatherCondition: weatherEligible ? input.weather?.condition.rawValue : nil,
            displayedTemperature: weatherEligible ? temperature : nil,
            hazardReason: weatherEligible ? input.weather?.outdoorUnsafeReason : nil,
            consent: input.weatherPreferenceEnabled)
        return context.cacheKey + "|recommendation=\(input.recommendation?.id ?? "-")"
            + "|plan=\(input.hasEligiblePlan ? 1 : 0)"
            + "|historyEligible=\(input.hasEligibleCompletedHistory ? 1 : 0)"
    }

    private static func featuredScheduledItem(_ items: [HomeTodayScheduledItem])
        -> HomeTodayScheduledItem? {
        let eligible = items.filter {
            $0.status == .scheduled || $0.status == .started || $0.status == .rescheduled
        }
        return eligible.sorted {
            if $0.scheduledDate != $1.scheduledDate {
                return $0.scheduledDate < $1.scheduledDate
            }
            return $0.occurrenceID < $1.occurrenceID
        }.first
    }

    private static func resolvedSuggestion(input: HomeCoachPresentationInput,
                                           weather: HomeCoachWeatherDisplay?)
        -> HomeRecommendation? {
        guard let recommendation = input.recommendation else { return nil }
        if recommendation.isOutdoor, weather?.isUnsafe == true {
            return input.indoorAlternative
        }
        return recommendation
    }

    private static func actionTitle(for recommendation: HomeRecommendation) -> String {
        switch recommendation.choice {
        case .cardio(let type, let indoor):
            if indoor {
                return String(localized: "Review indoor \(type.displayName.lowercased())",
                              bundle: FeatureLocalization.bundle)
            }
            return String(localized: "Review \(type.displayName.lowercased())",
                          bundle: FeatureLocalization.bundle)
        case .strength:
            return String(localized: "Review workout",
                          bundle: FeatureLocalization.bundle)
        }
    }

    private static func historyPhrase(from history: HomeWeeklyCoachHistory) -> String {
        let week = history.thisWeek
        if week.workoutCount > 0 {
            if week.strengthSessions > 0 {
                switch week.strengthSessions {
                case 1:
                    return String(localized: "You lifted once this week.", bundle: FeatureLocalization.bundle)
                case 2:
                    return String(localized: "You lifted twice this week.", bundle: FeatureLocalization.bundle)
                default:
                    return String(localized: "You lifted \(week.strengthSessions) times this week.",
                                  bundle: FeatureLocalization.bundle)
                }
            }
            return String(localized: "You completed \(week.workoutCount) sessions this week.",
                          bundle: FeatureLocalization.bundle)
        }
        let last = history.lastWeek
        if last.workoutCount > 0 {
            return String(localized: "Last week you completed \(last.workoutCount) sessions.",
                          bundle: FeatureLocalization.bundle)
        }
        if history.weekKey.isEmpty {
            return String(localized: "No workouts logged yet this week.",
                          bundle: FeatureLocalization.bundle)
        }
        return String(localized: "No workouts logged this week.",
                      bundle: FeatureLocalization.bundle)
    }

    private static func suggestionMessage(input: HomeCoachPresentationInput,
                                          recommendation: HomeRecommendation,
                                          weather: HomeCoachWeatherDisplay?,
                                          bucket: WorkoutTimeOfDay) -> String {
        var pieces = [historyPhrase(from: input.weeklyHistory)]
        if let weather {
            if weather.isUnsafe {
                let reason = weather.hazardReason ?? weather.conditionText.lowercased()
                pieces.append(String(localized: "It’s \(weather.conditionText.lowercased()) right now — \(reason), so this suggestion stays indoors.",
                                     bundle: FeatureLocalization.bundle))
            } else {
                pieces.append(String(localized: "It’s \(weather.conditionText.lowercased()) this \(bucket.displayName).",
                                     bundle: FeatureLocalization.bundle))
            }
        }
        let duration = recommendation.durationMinutes.map {
            String(localized: "a \($0)-minute ", bundle: FeatureLocalization.bundle)
        } ?? "a "
        pieces.append(String(localized: "Try \(duration)\(recommendation.title.lowercased()).",
                             bundle: FeatureLocalization.bundle))
        return pieces.joined(separator: " ")
    }

    private static func supportingRows(input: HomeCoachPresentationInput) -> [HomeCoachSupportingRow] {
        input.scheduledItems
            .filter { $0.status == .scheduled || $0.status == .started || $0.status == .rescheduled }
            .sorted { $0.scheduledDate < $1.scheduledDate }
            .map { item in
                HomeCoachSupportingRow(
                    id: item.occurrenceID,
                    title: item.title,
                    detail: String(localized: "\(HomeTodaySchedulePresenter.timeText(for: item.scheduledDate)) · \(item.durationMinutes) min",
                                   bundle: FeatureLocalization.bundle))
            }
    }

    private static func whyDetails(input: HomeCoachPresentationInput,
                                   weather: HomeCoachWeatherDisplay?,
                                   recommendation: HomeRecommendation? = nil) -> [String] {
        var details: [String] = []
        let week = input.weeklyHistory.thisWeek
        details.append(String(
            localized: "This week: \(week.strengthSessions) strength sessions, \(week.cardioSessions) cardio sessions, \(week.yogaSessions) yoga sessions across \(week.trainingDays) training days.",
            bundle: FeatureLocalization.bundle))
        if let recommendation {
            details.append(recommendation.title)
            details.append(recommendation.reason)
            if let note = recommendation.contextNote { details.append(note) }
        }
        if let weather {
            details.append(String(localized: "Current conditions: \(weather.accessibilityText). Observed within the last 30 minutes. \(weather.isUnsafe ? "Outdoor conditions are flagged unsafe." : "Outdoor conditions are suitable.")",
                                 bundle: FeatureLocalization.bundle))
        }
        let items = input.scheduledItems.filter {
            $0.status == .scheduled || $0.status == .started || $0.status == .rescheduled
        }
        for item in items {
            details.append(String(localized: "Scheduled: \(item.title) at \(HomeTodaySchedulePresenter.timeText(for: item.scheduledDate)).",
                                 bundle: FeatureLocalization.bundle))
        }
        if !input.weatherPreferenceEnabled {
            details.append(String(localized: "Weather use is off in Settings.",
                                 bundle: FeatureLocalization.bundle))
        }
        return details
    }
}
