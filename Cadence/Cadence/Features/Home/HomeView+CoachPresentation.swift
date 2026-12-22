import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct HomeCoachTodayProjection: Equatable {
    let presentation: HomeCoachPresentation
    let history: HomeWeeklyCoachHistory
}

enum HomeCoachWeatherFetchState: Equatable {
    case idle
    case checking
    case available
    case unavailable
}

extension HomeView {
    /// One settled projection per revision: history aggregation happens once
    /// and the same presentation value feeds the parent, card, strip and Why.
    var homeCoachPresentation: HomeCoachPresentation {
        cachedCoachProjection?.presentation ?? homeCoachTodayProjection().presentation
    }

    func homeCoachTodayProjection(now: Date = Date(),
                                 calendar: Calendar = MondayFirstCalendar.make())
        -> HomeCoachTodayProjection {
        let scheduled = todayScheduledItems(now: now, calendar: calendar)
        let history = homeWeeklyCoachHistory(now: now, calendar: calendar,
                                            scheduledItems: scheduled)
        let presentation = makeHomeCoachPresentation(history: history,
                                                     scheduledItems: scheduled,
                                                     now: now, calendar: calendar)
        return HomeCoachTodayProjection(presentation: presentation, history: history)
    }

    func makeHomeCoachPresentation(history: HomeWeeklyCoachHistory,
                                           scheduledItems: [HomeTodayScheduledItem],
                                           now: Date,
                                           calendar: Calendar,
                                           hasEligibleHistoryOverride: Bool? = nil)
        -> HomeCoachPresentation {
        let activeSession = homeCoachActiveSession
        let authorized = HomeWeatherProvider.shared.isWeatherAuthorized()
        let justSaved = homeJustSavedDayKey == Self.dayString(now) ? homeJustSavedWorkoutID : nil
        let indoor = indoorAlternative(for: recommendationState.recommendation)
        return HomeCoachPresentation.make(input: HomeCoachPresentationInput(
            now: now,
            calendar: calendar,
            isHydrating: !dashboardActivityReady || !displayRestoreComplete,
            activeSession: activeSession,
            scheduledItems: scheduledItems,
            indoorAlternative: indoor,
            justSavedWorkoutID: justSaved,
            hasEligibleCompletedHistory: hasEligibleHistoryOverride ?? hasEligibleCompletedHistory(now: now),
            hasEligiblePlan: hasEligiblePlan,
            weeklyHistory: history,
            recommendation: recommendationState.recommendation,
            weather: recommendationState.weather,
            weatherCachedAt: homeCoachWeatherCachedAt,
            weatherPreferenceEnabled: settings.useWeatherForCoach,
            weatherAuthorized: authorized,
            unit: settings.unit,
            historyRevision: historyRefreshToken.uuidString,
            sessionStateKey: activeSession?.sessionID?.uuidString ?? (activeSession == nil ? "none" : "watch"),
            selectedPlanID: homeCoachSelectedPlanID,
            excludedKeys: settings.excludedCardioTypes.map(\.rawValue),
            cardioTargetMinutes: dashboard.cardioDetail.targetMinutes,
            yogaMinutes: Int((weeklyIntent?.yogaMinutes ?? 0).rounded()),
            yogaTargetMinutes: settings.coachSchedulePreferences.weeklyYogaGoalMinutes,
            goalsKnown: true,
            weatherStatus: homeCoachWeatherStatus))
    }

    /// The real plan ID for the selected strength routine so the Coach card's
    /// revision and Why detail stay tied to the exact plan Review opens.
    private var homeCoachSelectedPlanID: String? {
        guard let recommendation = recommendationState.recommendation,
              case .strength(let routine) = recommendation.choice else { return nil }
        return routine.plan.id
    }

    private var homeCoachWeatherStatus: HomeCoachWeatherStatus {
        guard settings.useWeatherForCoach else { return .disabled }
        guard HomeWeatherProvider.shared.isWeatherAuthorized() else { return .denied }
        switch homeCoachWeatherFetchState {
        case .checking:
            return .checking
        case .available:
            return recommendationState.weather == nil ? .unavailable : .available
        case .unavailable:
            return recommendationState.weather == nil ? .unavailable : .available
        case .idle:
            return recommendationState.weather == nil ? .checking : .available
        }
    }

    var homeCoachActiveSession: HomeCoachActiveSession? {
        if let session = resumeSession {
            return HomeCoachActiveSession(
                sessionID: session.id,
                title: session.title.isEmpty ? String(localized: "Workout") : session.title,
                isWatchOwned: false,
                setsCount: session.setsCount)
        }
        if active.liveWorkout.active != nil {
            return HomeCoachActiveSession(sessionID: nil,
                                          title: String(localized: "Workout"),
                                          isWatchOwned: true,
                                          setsCount: 0)
        }
        return nil
    }

    private func hasEligibleCompletedHistory(now: Date) -> Bool {
        if homeHistorySnapshot.hasEligibleCompletedHistory { return true }
        // Previews/tests without a store can still inject fixture arrays.
        if sessions.contains(where: {
            $0.deletedAt == nil && $0.countsAsStrengthHistory && $0.date <= now
        }) { return true }
        if cardio.contains(where: {
            $0.deletedAt == nil && $0.end != nil && $0.start <= now
        }) { return true }
        return mindfulnessSessions.contains(where: {
            $0.kind == .yoga && $0.endedAt != nil && $0.start <= now
        })
    }

    private var hasEligiblePlan: Bool {
        scheduledWorkouts.contains { $0.isVisible }
            || workoutsTodayRows.contains {
                if case .planned = $0.status { return true }
                return false
            }
    }

    private func indoorAlternative(for recommendation: HomeRecommendation?) -> HomeRecommendation? {
        guard let recommendation, recommendation.isOutdoor else { return nil }
        let type: CardioType
        switch recommendation.choice {
        case .cardio(let original, _):
            type = original == .swim ? .cycle : original
        case .strength, .yoga, .goalAchieved, .browse:
            return nil
        }
        return HomeRecommendation(
            id: "indoor.preview.\(type.rawValue)",
            choice: .cardio(type: type, indoor: true),
            title: String(localized: "Indoor \(type.displayName)"),
            reason: recommendation.reason,
            contextNote: recommendation.contextNote,
            symbol: "figure.indoor.cycle",
            durationMinutes: recommendation.durationMinutes ?? 20,
            isOutdoor: false,
            timeOfDay: recommendation.timeOfDay,
            weather: nil,
            createdAt: recommendation.createdAt)
    }

    /// Handles the single primary action on the unified card, re-resolving
    /// stable IDs at the tap boundary.
    func performHomeCoachPrimary(_ presentation: HomeCoachPresentation) {
        guard let route = presentation.mainRoute else { return }
        performHomeCoachRoute(route)
    }

    func performHomeCoachAlternate(_ presentation: HomeCoachPresentation) {
        guard let route = presentation.alternateRoute else { return }
        if case .recommendation(let alternative) = route,
           presentation.intent == .scheduled {
            homeCoachIndoorPreview = alternative
            return
        }
        performHomeCoachRoute(route)
    }

    private func singleSession(_ id: UUID) -> WorkoutSession? {
        var descriptor = FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func performHomeCoachRoute(_ route: HomeCoachRoute) {
        switch route {
        case .resumeStrength(let id):
            if let session = active.strengthSession.flatMap({ $0.id == id ? $0 : nil })
                ?? resumableSessions.first(where: { $0.id == id })
                ?? singleSession(id) {
                resumeWeekSession(session)
            } else {
                markWorkoutHistoryChanged()
            }
        case .openOnWatch:
            active.present()
        case .scheduledOccurrence(let occurrenceID):
            guard let item = todayScheduledItems().first(where: { $0.occurrenceID == occurrenceID }) else {
                markWorkoutHistoryChanged()
                return
            }
            path.append(HomeRoute.plannedWorkoutDetail(item.recordID))
        case .workoutSummary(let id):
            // The "just saved" prompt is one-shot: once the athlete opens the
            // summary it must not stick on Today as "View summary" all day.
            clearHomeJustSavedWorkout()
            path.append(HomeRoute.strengthSummary(id))
        case .recommendation(let recommendation):
            // Review opens the plan editor or cardio overview directly; no
            // intermediate review sheet.
            startHomeRecommendation(recommendation)
        case .browseRoutines:
            path.append(HomeRoute.savedWorkouts)
        case .findExercises:
            rootTabSelection.wrappedValue = .search
        case .viewThisWeek:
            rootTabSelection.wrappedValue = .progress
        }
    }

    func openHomeCoachWorkoutSummary(_ id: UUID) {
        clearHomeJustSavedWorkout()
        path.append(HomeRoute.strengthSummary(id))
    }

    /// Clears the one-shot post-workout "View summary" state. Called when the
    /// summary is opened, a new workout starts, or the local day rolls over.
    func clearHomeJustSavedWorkout() {
        guard homeJustSavedWorkoutID != nil || homeJustSavedDayKey != nil else { return }
        homeJustSavedWorkoutID = nil
        homeJustSavedDayKey = nil
    }

    /// History for the unified card and extended cache key. Reuses the existing
    /// weekly-history builder once and reuses its values to build the cache key
    /// context rather than traversing the history lists twice.
    func homeWeeklyCoachHistory(now: Date = Date(),
                                calendar: Calendar = MondayFirstCalendar.make(),
                                scheduledItems: [HomeTodayScheduledItem]? = nil)
        -> HomeWeeklyCoachHistory {
        let items = scheduledItems ?? todayScheduledItems(now: now, calendar: calendar)
        let scheduledLegacy = HomeTodaySchedulePresenter.coachItems(items)
        let weatherDisplay = HomeWeatherEligibility.display(
            snapshot: recommendationState.weather,
            cachedAt: homeCoachWeatherCachedAt,
            now: now,
            preferenceEnabled: settings.useWeatherForCoach,
            authorized: HomeWeatherProvider.shared.isWeatherAuthorized(),
            unit: settings.unit)
        let history = HomeWeeklyCoachHistory.make(
            sessions: sessions,
            cardio: cardio,
            mindfulness: mindfulnessSessions,
            now: now,
            weather: weatherDisplay == nil ? nil : recommendationState.weather,
            recommendation: recommendationState.recommendation,
            scheduledToday: scheduledLegacy,
            refreshContext: nil)
        return homeCoachHistoryWithContext(
            base: history, scheduledItems: items,
            weatherDisplayAvailable: weatherDisplay != nil,
            hazardReason: weatherDisplay?.hazardReason,
            now: now, calendar: calendar)
    }

    /// Wraps a value-only weekly history built off the main actor with the
    /// current settled dashboard refresh context.
    func homeCoachHistoryWithContext(base history: HomeWeeklyCoachHistory,
                                     scheduledItems items: [HomeTodayScheduledItem],
                                     weatherDisplayAvailable: Bool,
                                     hazardReason: String?,
                                     now: Date,
                                     calendar: Calendar) -> HomeWeeklyCoachHistory {
        let scheduleKey = items.map {
            "\($0.occurrenceID)@\(Int($0.scheduledDate.timeIntervalSince1970))#\($0.status.rawValue)"
        }.joined(separator: ",")
        let totals = "\(history.thisWeek.strengthSessions)/\(history.thisWeek.cardioSessions)/\(history.thisWeek.yogaSessions)/\(history.thisWeek.trainingDays)"
        let temperature = recommendationState.weather?.temperatureCelsius.map {
            Int(($0 * 9 / 5 + 32).rounded())
        }
        let context = HomeCoachRefreshContext(
            localDayKey: Self.dayString(now),
            timeBucket: WorkoutTimeOfDay(date: now, calendar: calendar),
            timeZoneIdentifier: calendar.timeZone.identifier,
            localeIdentifier: Locale.current.identifier,
            unit: settings.unit,
            ownerID: "owner",
            historyRevision: historyRefreshToken.uuidString,
            displayedTotals: totals,
            scheduleKey: scheduleKey,
            sessionState: active.liveWorkout.active.map { _ in "active" } ?? "none",
            selectedPlanID: homeCoachSelectedPlanID,
            excludedKeys: settings.excludedCardioTypes.map(\.rawValue),
            weatherEligible: weatherDisplayAvailable,
            weatherCondition: weatherDisplayAvailable ? recommendationState.weather?.condition.rawValue : nil,
            displayedTemperature: weatherDisplayAvailable ? temperature : nil,
            hazardReason: hazardReason,
            consent: settings.useWeatherForCoach)
        return HomeWeeklyCoachHistory(
            thisWeek: history.thisWeek,
            lastWeek: history.lastWeek,
            weekKey: history.weekKey,
            moment: history.moment,
            refreshContext: context)
    }
}
