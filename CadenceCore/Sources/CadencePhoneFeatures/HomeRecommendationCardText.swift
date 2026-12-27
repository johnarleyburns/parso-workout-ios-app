import CadenceCore
import CadenceFeatures
import Foundation

/// What fills the room left on the Recommended for You card. The card keeps one
/// height, so it takes the first of these texts that fits whole; each kind of
/// recommendation has shorter ones to fall back on, and none is ever cut.
public enum HomeRecommendationCardText {
    /// Fullest first.
    public static func fillers(for recommendation: HomeRecommendation) -> [String] {
        let texts: [String]
        switch recommendation.choice {
        case .strength(let routine):
            texts = routine.plan.items.count == 1
                ? single(routine.plan.items[0], recommendation)
                : names(routine.exerciseNames.map(\.localizedExerciseName))
        case .cardio, .yoga:
            texts = towardsGoal(recommendation)
        case .goalAchieved, .browse:
            texts = [recommendation.reason] + sentences(recommendation.reason).sorted { $0.count > $1.count }
        }
        var seen = Set<String>()
        return texts.filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// "Back Squat · Bench Press +2": as many whole names as fit.
    static func names(_ names: [String]) -> [String] {
        stride(from: names.count, through: 1, by: -1).map { shown in
            let list = names.prefix(shown).joined(separator: " · ")
            return shown == names.count ? list : "\(list) +\(names.count - shown)"
        }
    }

    /// The title already is the exercise, so the sets and the muscles follow.
    private static func single(_ item: PlanItem, _ recommendation: HomeRecommendation) -> [String] {
        let sets = (item.targetSets ?? recommendation.sets).flatMap { sets in item.reps.map { "\(sets) × \($0)" } }
        let muscles = recommendation.targetMuscleGroups.map(\.displayName).joined(separator: " · ")
        return [[sets, muscles].compactMap { $0 }.joined(separator: " · "), muscles, sets ?? ""]
    }

    private static func towardsGoal(_ recommendation: HomeRecommendation) -> [String] {
        let goal = recommendation.minutesToGoal.map {
            String(localized: "\($0) min to your weekly goal", bundle: FeatureLocalization.bundle)
        }
        var effort: String?
        if let rounds = recommendation.intervalRounds, let work = recommendation.intervalWorkSeconds {
            effort = "\(rounds) × \(work / 60):" + String(format: "%02d", work % 60)
        } else if recommendation.intensity == .moderate {
            effort = String(localized: "Moderate", bundle: FeatureLocalization.bundle)
        }
        return [[effort, goal].compactMap { $0 }.joined(separator: " · "), goal ?? "", effort ?? ""]
    }

    static func sentences(_ text: String) -> [String] {
        var found: [String] = [], current = ""
        for character in text {
            current.append(character)
            if character == "." || character == "。" {
                found.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            }
        }
        return found + [current.trimmingCharacters(in: .whitespaces)]
    }
}
