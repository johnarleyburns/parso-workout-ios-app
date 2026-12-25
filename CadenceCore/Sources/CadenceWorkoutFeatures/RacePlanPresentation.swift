import CadenceCore
import CadenceFeatures
import Foundation

/// The words of a race plan.
public enum RacePlanPresentation {
    private static var bundle: Bundle { FeatureLocalization.bundle }

    public static func name(_ goal: RaceGoal) -> String {
        switch goal {
        case .fiveK: return String(localized: "5K", bundle: bundle)
        case .tenK: return String(localized: "10K", bundle: bundle)
        case .halfMarathon: return String(localized: "Half marathon", bundle: bundle)
        case .marathon: return String(localized: "Marathon", bundle: bundle)
        case .sprintTriathlon: return String(localized: "Sprint triathlon", bundle: bundle)
        case .olympicTriathlon: return String(localized: "Olympic triathlon", bundle: bundle)
        }
    }

    public static func title(_ kind: RacePlanSession.Kind) -> String {
        switch kind {
        case .easy: return String(localized: "Easy run", bundle: bundle)
        case .long: return String(localized: "Long run", bundle: bundle)
        case .hard: return String(localized: "Hard run", bundle: bundle)
        case .swim: return String(localized: "Swim", bundle: bundle)
        case .bike: return String(localized: "Easy ride", bundle: bundle)
        case .longBike: return String(localized: "Long ride", bundle: bundle)
        case .brick: return String(localized: "Long ride, then a short run", bundle: bundle)
        case .race: return String(localized: "Race day", bundle: bundle)
        }
    }

    /// How to do it, in a sentence.
    public static func how(_ kind: RacePlanSession.Kind) -> String {
        switch kind {
        case .easy: return String(localized: "Easy enough to talk in full sentences.", bundle: bundle)
        case .long: return String(localized: "Easy pace the whole way. Walk breaks are fine.", bundle: bundle)
        case .hard: return String(localized: "Warm up easily, run about half of it hard with easy breaks, then cool down.", bundle: bundle)
        case .swim: return String(localized: "Split it into short swims with rests.", bundle: bundle)
        case .bike: return String(localized: "Easy effort at a light, quick pedal.", bundle: bundle)
        case .longBike: return String(localized: "Easy effort the whole way.", bundle: bundle)
        case .brick: return String(localized: "Ride easily, then run 10 minutes right after, to get used to running off the bike.", bundle: bundle)
        case .race: return String(localized: "Start slower than feels right. Good luck!", bundle: bundle)
        }
    }

    public static func phase(_ phase: RacePlanWeek.Phase) -> String {
        switch phase {
        case .build: return String(localized: "Build", bundle: bundle)
        case .lighter: return String(localized: "Lighter week", bundle: bundle)
        case .taper: return String(localized: "Ease off", bundle: bundle)
        case .race: return String(localized: "Race week", bundle: bundle)
        }
    }

    public static func distance(_ session: RacePlanSession, unit: DistanceUnitPreference) -> String {
        session.type == .swim ? DistanceFormat.swimDistance(session.meters, yards: unit == .miles)
            : DistanceFormat.total(session.meters, unit: unit)
    }

    /// The Calendar entry's name, such as "Long run, 16.0 km".
    public static func calendarTitle(_ session: RacePlanSession, goal: RaceGoal, unit: DistanceUnitPreference) -> String {
        session.kind == .race ? "\(title(.race)): \(name(goal))" : "\(title(session.kind)), \(distance(session, unit: unit))"
    }

    public static func weekSummary(_ week: RacePlanWeek, unit: DistanceUnitPreference) -> String {
        [CardioType.swim, .cycle, .run].compactMap { type in
            let meters = week.meters(of: type)
            guard meters > 0 else { return nil }
            let amount = type == .swim ? DistanceFormat.swimDistance(meters, yards: unit == .miles)
                : DistanceFormat.total(meters, unit: unit)
            return "\(type.displayName) \(amount)"
        }.joined(separator: " · ")
    }

    public static func failure(_ error: Error) -> String {
        switch error as? RacePlanBuilder.Failure {
        case .tooSoon:
            return String(localized: "That is too soon for a plan. Pick a race at least 4 weeks away.", bundle: bundle)
        case .tooFar:
            return String(localized: "That is too far off. Plans cover up to 30 weeks, so come back closer to the race.", bundle: bundle)
        case nil:
            return String(localized: "The plan could not be made. Try again.", bundle: bundle)
        }
    }
}
