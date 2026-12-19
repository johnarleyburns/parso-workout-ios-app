import CadenceCore
import CadenceFeatures
import Foundation

public struct HomeCoachPreviewStrength: Equatable, Sendable {
    public let routineName: String
    public let exerciseCount: Int
    public let totalSets: Int
    public let reps: Int?
    public let durationMinutes: Int?
    public let keyExercises: [String]
    public let targetMuscleGroups: [MuscleGroup]
    public let planID: String

    public init(routineName: String, exerciseCount: Int, totalSets: Int,
                reps: Int?, durationMinutes: Int?, keyExercises: [String],
                targetMuscleGroups: [MuscleGroup], planID: String) {
        self.routineName = routineName
        self.exerciseCount = exerciseCount
        self.totalSets = totalSets
        self.reps = reps
        self.durationMinutes = durationMinutes
        self.keyExercises = keyExercises
        self.targetMuscleGroups = targetMuscleGroups
        self.planID = planID
    }

    public var keyExerciseLine: String {
        guard !keyExercises.isEmpty else { return "" }
        if keyExercises.count <= 2 { return keyExercises.joined(separator: ", ") }
        return keyExercises.prefix(2).joined(separator: ", ") + " +\(keyExercises.count - 2)"
    }
}

public struct HomeCoachPreviewCardio: Equatable, Sendable {
    public let sport: CardioType
    public let indoor: Bool
    public let minutes: Int
    public let mode: HomeRecommendationMode?
    public let intensity: HomeRecommendationIntensity?

    public init(sport: CardioType, indoor: Bool, minutes: Int,
                mode: HomeRecommendationMode?, intensity: HomeRecommendationIntensity?) {
        self.sport = sport
        self.indoor = indoor
        self.minutes = minutes
        self.mode = mode
        self.intensity = intensity
    }
}

public struct HomeCoachPreviewBoxing: Equatable, Sendable {
    public let rounds: Int?
    public let workSeconds: Int?
    public let restSeconds: Int?

    public init(rounds: Int?, workSeconds: Int?, restSeconds: Int?) {
        self.rounds = rounds
        self.workSeconds = workSeconds
        self.restSeconds = restSeconds
    }
}

public struct HomeCoachPreviewYoga: Equatable, Sendable {
    public let flowName: String
    public let minutes: Int
    public let poseCount: Int

    public init(flowName: String, minutes: Int, poseCount: Int) {
        self.flowName = flowName
        self.minutes = minutes
        self.poseCount = poseCount
    }
}

public struct HomeCoachPreviewAchieved: Equatable, Sendable {
    public let lifts: Int
    public let trainingDays: Int
    public let cardioMinutes: Int
    public let cardioTargetMinutes: Int
    public let yogaMinutes: Int
    public let yogaTargetMinutes: Int

    public init(lifts: Int, trainingDays: Int, cardioMinutes: Int,
                cardioTargetMinutes: Int, yogaMinutes: Int = 0,
                yogaTargetMinutes: Int = 0) {
        self.lifts = lifts
        self.trainingDays = trainingDays
        self.cardioMinutes = cardioMinutes
        self.cardioTargetMinutes = cardioTargetMinutes
        self.yogaMinutes = yogaMinutes
        self.yogaTargetMinutes = yogaTargetMinutes
    }
}

public enum HomeCoachPreviewDetail: Equatable, Sendable {
    case strength(HomeCoachPreviewStrength)
    case cardio(HomeCoachPreviewCardio)
    case boxing(HomeCoachPreviewBoxing)
    case yoga(HomeCoachPreviewYoga)
    case goalAchieved(HomeCoachPreviewAchieved)
    case status(summary: String?)
}

/// One immutable recommendation preview published together with its route.
/// The card renders only this value; navigation uses `route` so Review always
/// opens the exact recommendation the athlete saw.
public struct HomeCoachPreview: Equatable, Sendable {
    public let id: String
    public let route: HomeCoachRoute
    public let symbol: String
    public let title: String
    public let summary: String?
    public let rationale: String
    public let actionTitle: String
    public let actionSymbol: String
    public let detail: HomeCoachPreviewDetail
    public let evidence: [String]
    public let isOutdoor: Bool

    public init(id: String, route: HomeCoachRoute, symbol: String, title: String,
                summary: String?, rationale: String, actionTitle: String,
                actionSymbol: String, detail: HomeCoachPreviewDetail,
                evidence: [String], isOutdoor: Bool) {
        self.id = id
        self.route = route
        self.symbol = symbol
        self.title = title
        self.summary = summary
        self.rationale = rationale
        self.actionTitle = actionTitle
        self.actionSymbol = actionSymbol
        self.detail = detail
        self.evidence = evidence
        self.isOutdoor = isOutdoor
    }

    public static func make(recommendation: HomeRecommendation,
                            route: HomeCoachRoute,
                            actionTitle: String,
                            history: HomeWeeklyCoachHistory,
                            cardioTargetMinutes: Double,
                            yogaMinutes: Int = 0,
                            yogaTargetMinutes: Int = 0) -> HomeCoachPreview {
        switch recommendation.choice {
        case .strength(let routine):
            let items = routine.plan.items
            let totalSets = recommendation.sets ?? routine.plannedSetTotal
            let allSameReps = items.first?.reps
            let reps = items.allSatisfy({ $0.reps == allSameReps }) ? allSameReps : nil
            let strength = HomeCoachPreviewStrength(
                routineName: routine.title,
                exerciseCount: routine.exerciseCount,
                totalSets: totalSets,
                reps: reps,
                durationMinutes: recommendation.durationMinutes,
                keyExercises: routine.exerciseNames,
                targetMuscleGroups: recommendation.targetMuscleGroups,
                planID: routine.plan.id)
            let summary: String?
            if items.count == 1 {
                let sets = items.first?.targetSets ?? totalSets
                var parts: [String] = []
                if let reps = items.first?.reps {
                    parts.append(String(localized: "\(sets) sets × \(reps) reps",
                                        bundle: FeatureLocalization.bundle))
                } else {
                    parts.append(String(localized: "\(sets) sets",
                                        bundle: FeatureLocalization.bundle))
                }
                if let muscle = recommendation.primaryMuscle
                    ?? recommendation.targetMuscleGroups.first {
                    parts.append(muscle.displayName)
                }
                if let equipment = recommendation.equipment {
                    parts.append(equipment.displayName)
                }
                summary = parts.joined(separator: " · ")
            } else {
                var parts: [String] = [
                    String(localized: "\(routine.exerciseCount) lifts",
                           bundle: FeatureLocalization.bundle),
                    String(localized: "\(totalSets) sets",
                           bundle: FeatureLocalization.bundle)
                ]
                if let duration = recommendation.durationMinutes {
                    parts.append(String(localized: "About \(duration) min",
                                        bundle: FeatureLocalization.bundle))
                } else if let reps {
                    parts.append(String(localized: "\(reps) reps",
                                        bundle: FeatureLocalization.bundle))
                }
                summary = parts.joined(separator: " · ")
            }
            return HomeCoachPreview(
                id: recommendation.id,
                route: route,
                symbol: recommendation.symbol,
                title: recommendation.title,
                summary: summary,
                rationale: recommendation.reason,
                actionTitle: actionTitle,
                actionSymbol: recommendation.symbol,
                detail: .strength(strength),
                evidence: recommendation.evidence,
                isOutdoor: false)

        case .cardio(let type, let indoor):
            let minutes = recommendation.durationMinutes ?? 0
            if type == .boxing {
                let boxing = HomeCoachPreviewBoxing(
                    rounds: recommendation.intervalRounds,
                    workSeconds: recommendation.intervalWorkSeconds,
                    restSeconds: recommendation.intervalRestSeconds)
                let summary: String?
                if let rounds = recommendation.intervalRounds,
                   let work = recommendation.intervalWorkSeconds,
                   let rest = recommendation.intervalRestSeconds {
                    summary = String(
                        localized: "\(rounds) rounds × \(work)s work · \(rest)s rest",
                        bundle: FeatureLocalization.bundle)
                } else {
                    summary = nil
                }
                return HomeCoachPreview(
                    id: recommendation.id,
                    route: route,
                    symbol: recommendation.symbol,
                    title: recommendation.title,
                    summary: summary,
                    rationale: recommendation.reason,
                    actionTitle: actionTitle,
                    actionSymbol: recommendation.symbol,
                    detail: .boxing(boxing),
                    evidence: recommendation.evidence,
                    isOutdoor: false)
            }
            let cardio = HomeCoachPreviewCardio(
                sport: type, indoor: indoor, minutes: minutes,
                mode: recommendation.mode,
                intensity: recommendation.intensity)
            var parts: [String] = []
            if minutes > 0 {
                parts.append(String(localized: "\(minutes) min",
                                    bundle: FeatureLocalization.bundle))
            }
            if let mode = recommendation.mode { parts.append(mode.displayName) }
            if let intensity = recommendation.intensity { parts.append(intensity.displayName) }
            return HomeCoachPreview(
                id: recommendation.id,
                route: route,
                symbol: recommendation.symbol,
                title: recommendation.title,
                summary: parts.isEmpty ? nil : parts.joined(separator: " · "),
                rationale: recommendation.reason,
                actionTitle: actionTitle,
                actionSymbol: recommendation.symbol,
                detail: .cardio(cardio),
                evidence: recommendation.evidence,
                isOutdoor: recommendation.isOutdoor)

        case .yoga(let flowName, let minutes, let poseCount):
            let yoga = HomeCoachPreviewYoga(flowName: flowName, minutes: minutes,
                                            poseCount: poseCount)
            let summary = String(
                localized: "\(minutes) min · \(poseCount) poses",
                bundle: FeatureLocalization.bundle)
            return HomeCoachPreview(
                id: recommendation.id,
                route: route,
                symbol: recommendation.symbol,
                title: flowName,
                summary: summary,
                rationale: recommendation.reason,
                actionTitle: actionTitle,
                actionSymbol: recommendation.symbol,
                detail: .yoga(yoga),
                evidence: recommendation.evidence,
                isOutdoor: false)

        case .goalAchieved:
            return goalAchieved(recommendation: recommendation,
                                history: history,
                                cardioTargetMinutes: cardioTargetMinutes,
                                yogaMinutes: yogaMinutes,
                                yogaTargetMinutes: yogaTargetMinutes)

        case .browse:
            return HomeCoachPreview(
                id: recommendation.id,
                route: .browseRoutines,
                symbol: recommendation.symbol,
                title: recommendation.title,
                summary: nil,
                rationale: recommendation.reason,
                actionTitle: String(localized: "Browse routines",
                                    bundle: FeatureLocalization.bundle),
                actionSymbol: "list.bullet",
                detail: .status(summary: nil),
                evidence: recommendation.evidence,
                isOutdoor: false)
        }
    }

    public static func goalAchieved(recommendation: HomeRecommendation,
                                    history: HomeWeeklyCoachHistory,
                                    cardioTargetMinutes: Double,
                                    yogaMinutes: Int = 0,
                                    yogaTargetMinutes: Int = 0) -> HomeCoachPreview {
        let week = history.thisWeek
        let achieved = HomeCoachPreviewAchieved(
            lifts: week.strengthSessions,
            trainingDays: week.trainingDays,
            cardioMinutes: week.cardioMinutes,
            cardioTargetMinutes: Int(cardioTargetMinutes.rounded()),
            yogaMinutes: yogaMinutes,
            yogaTargetMinutes: yogaTargetMinutes)
        let summary = String(
            localized: "\(week.strengthSessions) lifts · \(week.trainingDays) days · \(week.cardioMinutes) of \(Int(cardioTargetMinutes.rounded())) cardio min",
            bundle: FeatureLocalization.bundle)
        return HomeCoachPreview(
            id: recommendation.id,
            route: .viewThisWeek,
            symbol: recommendation.symbol,
            title: recommendation.title,
            summary: summary,
            rationale: recommendation.reason,
            actionTitle: String(localized: "View this week",
                                bundle: FeatureLocalization.bundle),
            actionSymbol: "chart.bar.fill",
            detail: .goalAchieved(achieved),
            evidence: recommendation.evidence,
            isOutdoor: false)
    }

    public static func status(id: String,
                              route: HomeCoachRoute,
                              symbol: String,
                              title: String,
                              summary: String?,
                              rationale: String,
                              actionTitle: String,
                              actionSymbol: String,
                              isOutdoor: Bool = false,
                              evidence: [String] = []) -> HomeCoachPreview {
        HomeCoachPreview(
            id: id, route: route, symbol: symbol, title: title, summary: summary,
            rationale: rationale, actionTitle: actionTitle, actionSymbol: actionSymbol,
            detail: .status(summary: summary), evidence: evidence, isOutdoor: isOutdoor)
    }
}
