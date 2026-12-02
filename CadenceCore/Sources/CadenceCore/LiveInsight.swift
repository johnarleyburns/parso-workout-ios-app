import Foundation

/// Deterministic "what is notable right now" for a live strength set. The app computes the
/// insight; the language model (if present) may only reword it. Foundation-only, no model.
public struct LiveSet: Equatable, Sendable {
    /// Display unit (kg or lb), already converted.
    public var weight: Double
    public var reps: Int
    public init(weight: Double, reps: Int) { self.weight = weight; self.reps = reps }
}

public struct WeeklyMuscle: Equatable, Sendable {
    public var name: String
    public var done: Int
    public var target: Int
    public init(name: String, done: Int, target: Int) {
        self.name = name; self.done = done; self.target = target
    }
}

public struct LiveInsightInput: Equatable, Sendable {
    public var exerciseName: String
    /// "kg" | "lb"
    public var unit: String
    /// Owner's working sets so far, in order.
    public var today: [LiveSet]
    /// Same exercise, previous session, in order.
    public var lastTime: [LiveSet]
    /// Best estimated 1RM before this session, in the display unit.
    public var priorBestE1RM: Double?
    public var remainingSets: Int
    public var weeklyMuscle: WeeklyMuscle?
    public var workoutsThisWeek: Int
    /// All exercises, owner only.
    public var sessionWorkingSets: Int
    /// All exercises, display unit.
    public var sessionVolume: Double
    public var formula: OneRepMaxFormula

    public init(exerciseName: String, unit: String, today: [LiveSet], lastTime: [LiveSet] = [],
                priorBestE1RM: Double? = nil, remainingSets: Int = 0,
                weeklyMuscle: WeeklyMuscle? = nil, workoutsThisWeek: Int = 0,
                sessionWorkingSets: Int = 0, sessionVolume: Double = 0,
                formula: OneRepMaxFormula = .epley) {
        self.exerciseName = exerciseName; self.unit = unit; self.today = today
        self.lastTime = lastTime; self.priorBestE1RM = priorBestE1RM
        self.remainingSets = remainingSets; self.weeklyMuscle = weeklyMuscle
        self.workoutsThisWeek = workoutsThisWeek
        self.sessionWorkingSets = sessionWorkingSets; self.sessionVolume = sessionVolume
        self.formula = formula
    }
}

public struct LiveInsight: Equatable, Sendable, Identifiable {
    public enum Kind: String, Sendable, CaseIterable {
        case e1rmPR, loadUp, repsUp, fatigueDrop, volumeVsLast, lastTimeRecap, baseline,
             weeklyMuscle, streak
        /// Floor kinds: always available, so the card is never empty.
        case sessionTally, sessionStart
    }
    /// Which published evidence backs this insight (CLAUDE.md: every coach output cites science).
    /// The app maps a topic to CitationRegistry ids; `.none` means purely factual (no claim).
    public enum Topic: String, Sendable {
        case progressiveOverload, restBetweenSets, weeklyVolume, none
    }

    public let kind: Kind
    public let score: Int
    public let topic: Topic
    /// Always-correct sentence built from the numbers. Shown whenever the model is
    /// unavailable, slow, or rejected by `CoachTextGuard`.
    public let text: String
    public var id: String { "\(kind.rawValue)|\(text)" }
}

public extension LiveInsight.Topic {
    /// Existing registry ids; never invent a study. Every non-`.none` topic must
    /// resolve through `CitationRegistry` (regression-tested).
    var citationIds: [String] {
        switch self {
        case .progressiveOverload:
            return ["schoenfeld2021", "acsmResistanceTraining2002"]
        case .restBetweenSets:
            return ["parejaBlancoRecovery2020"]
        case .weeklyVolume:
            return ["volumeDoseResponse"]
        case .none:
            return []
        }
    }
}

/// Pure assembly of the live input. The app gathers session/cache values; this
/// builder owns unit conversion, the pre-session e1RM cutoff, and the weekly
/// target so those rules are headless-tested.
public enum LiveInsightInputBuilder {
    public static let weeklyTarget = 12

    public static func make(exerciseName: String,
                            unit: MeasurementUnitPreference,
                            today: [SetSample],
                            lastTime: [SetSample],
                            priorSamples: [SetSample],
                            sessionDate: Date,
                            pendingOwnerSets: Int,
                            primaryMuscle: MuscleGroup?,
                            weeklyMuscleSets: [MuscleGroup: Double],
                            workoutsThisWeek: Int,
                            sessionWorkingSets: Int,
                            sessionVolumeKg: Double,
                            formula: OneRepMaxFormula) -> LiveInsightInput {
        func live(_ sample: SetSample) -> LiveSet {
            LiveSet(weight: WorkoutMath.display(sample.weight, in: unit), reps: sample.reps)
        }
        let todaySets = today
            .filter { !$0.isWarmup && $0.reps > 0 && $0.weight > 0 }
            .map(live)
        let lastSets = lastTime
            .filter { !$0.isWarmup && $0.reps > 0 && $0.weight > 0 }
            .map(live)
        let priorBest = priorSamples
            .filter { !$0.isWarmup && $0.reps > 0 && $0.weight > 0 && $0.date < sessionDate }
            .map { AssessmentMath.e1RM(weight: $0.weight, reps: $0.reps, formula: formula) }
            .max()
            .map { WorkoutMath.display($0, in: unit) }

        let weekly: WeeklyMuscle? = {
            guard let primaryMuscle, !weeklyMuscleSets.isEmpty else { return nil }
            return WeeklyMuscle(
                name: primaryMuscle.displayName,
                done: Int(max(0, weeklyMuscleSets[primaryMuscle] ?? 0).rounded()),
                target: weeklyTarget)
        }()

        let name = exerciseName.trimmingCharacters(in: .whitespacesAndNewlines)
        return LiveInsightInput(
            exerciseName: name.isEmpty ? "Workout" : name,
            unit: unit.abbreviation,
            today: todaySets,
            lastTime: lastSets,
            priorBestE1RM: priorBest,
            remainingSets: max(0, pendingOwnerSets),
            weeklyMuscle: weekly,
            workoutsThisWeek: max(0, workoutsThisWeek),
            sessionWorkingSets: max(0, sessionWorkingSets),
            sessionVolume: WorkoutMath.display(max(0, sessionVolumeKg), in: unit),
            formula: formula)
    }
}

public enum LiveInsightEngine {
    public static func candidates(_ i: LiveInsightInput) -> [LiveInsight] {
        var out: [LiveInsight] = []
        let u = i.unit, name = i.exerciseName, n = i.today.count
        func add(_ k: LiveInsight.Kind, _ s: Int, _ t: LiveInsight.Topic, _ text: String) {
            out.append(LiveInsight(kind: k, score: s, topic: t, text: text))
        }

        if let cur = i.today.last {
            let idx = n - 1
            let e = estimated1RM(cur, formula: i.formula)
            if let best = i.priorBestE1RM, e > best * 1.005 {
                add(.e1rmPR, 100, .progressiveOverload,
                    "Estimated 1RM \(f(e)) \(u) on \(name), a new best (previous \(f(best)) \(u)).")
            } else if i.priorBestE1RM == nil, i.lastTime.isEmpty {
                add(.baseline, 40, .none,
                    "First \(name) on record: this set puts your estimated 1RM near \(f(e)) \(u).")
            }
            if idx < i.lastTime.count {
                let prev = i.lastTime[idx]
                if cur.weight > prev.weight + 0.01 {
                    add(.loadUp, 85, .progressiveOverload,
                        "Set \(idx + 1) of \(name): \(f(cur.weight)) \(u), \(f(cur.weight - prev.weight)) \(u) more than last time.")
                } else if abs(cur.weight - prev.weight) <= 0.01, cur.reps > prev.reps {
                    add(.repsUp, 80, .progressiveOverload,
                        "Set \(idx + 1): \(cur.reps) reps at \(f(cur.weight)) \(u), up from \(prev.reps) last time.")
                }
            }
            if n >= 3, i.remainingSets > 0,
               i.today.allSatisfy({ abs($0.weight - cur.weight) <= 0.01 }),
               let first = i.today.first, first.reps - cur.reps >= 3 {
                add(.fatigueDrop, 70, .restBetweenSets,
                    "Reps fell from \(first.reps) to \(cur.reps) over \(n) sets at \(f(cur.weight)) \(u); a longer rest before set \(n + 1) is one option.")
            }
            if n >= 2, i.lastTime.count >= n {
                let vt = i.today.reduce(0) { $0 + $1.weight * Double($1.reps) }
                let vl = i.lastTime.prefix(n).reduce(0) { $0 + $1.weight * Double($1.reps) }
                if vl > 0 {
                    let pct = Int(((vt - vl) / vl * 100).rounded())
                    if abs(pct) >= 5 {
                        add(.volumeVsLast, pct > 0 ? 60 : 45, .progressiveOverload,
                            "Volume after \(n) sets: \(f(vt.rounded())) \(u), \(abs(pct))% \(pct > 0 ? "above" : "below") last time.")
                    }
                }
            }
        } else if !i.lastTime.isEmpty {
            let recap = i.lastTime.prefix(4).map { "\(f($0.weight)) × \($0.reps)" }.joined(separator: ", ")
            add(.lastTimeRecap, 55, .none, "Last time on \(name) (\(u) × reps): \(recap).")
        }
        if let m = i.weeklyMuscle, m.done < m.target {
            add(.weeklyMuscle, 50, .weeklyVolume,
                "\(m.name): \(m.done) of \(m.target) weekly sets done.")
        }
        if i.workoutsThisWeek >= 2 {
            add(.streak, 20, .none, "This is workout \(i.workoutsThisWeek) this week.")
        }
        // Floor: guarantees at least one candidate, so Coach says is always shown.
        if i.sessionWorkingSets > 0 {
            add(.sessionTally, 25, .none,
                "\(i.sessionWorkingSets) working sets so far, \(f(i.sessionVolume.rounded())) \(u) total volume.")
        } else {
            add(.sessionStart, 10, .none,
                "Nothing logged yet today. Log a set and Coach compares it with your history.")
        }
        return out
    }

    /// Shared formula with the rest of the app so the live line cannot disagree
    /// with the PR/history surfaces.
    static func estimated1RM(_ set: LiveSet, formula: OneRepMaxFormula) -> Double {
        AssessmentMath.e1RM(weight: set.weight, reps: set.reps, formula: formula)
    }

    static func f(_ v: Double) -> String {
        let r = (v * 10).rounded() / 10
        return r == r.rounded() ? String(Int(r)) : String(format: "%.1f", r)
    }
}

/// Anti-repetition: never the same sentence twice, and a kind shown in the last 3 picks is
/// penalised. There is no minimum score: the card is always shown.
public struct LiveInsightLedger: Equatable, Sendable {
    public private(set) var shown: [LiveInsight] = []
    public init() {}

    public mutating func pick(from candidates: [LiveInsight]) -> LiveInsight? {
        let seen = Set(shown.map(\.text))
        let recent = shown.suffix(3).map(\.kind)
        let ranked = candidates.compactMap { insight -> (insight: LiveInsight, adjusted: Int)? in
            guard !seen.contains(insight.text) else { return nil }
            let penalty = 40 * recent.filter { $0 == insight.kind }.count
            return (insight, insight.score - penalty)
        }.sorted { lhs, rhs in
            lhs.adjusted != rhs.adjusted
                ? lhs.adjusted > rhs.adjusted
                : lhs.insight.kind.rawValue < rhs.insight.kind.rawValue
        }
        // nil only when every candidate sentence was already shown; the caller keeps the current line.
        guard let best = ranked.first else { return nil }
        shown.append(best.insight)
        return best.insight
    }
}

/// A reworded line is accepted only if every number in it already appears in the fact.
public enum CoachTextGuard {
    static let banned = ["keep it up", "great work", "stay consistent", "one session completed",
                         "you've got this", "you’ve got this", "listen to your body",
                         "crush it", "crushing it", "you are doing great", "you're doing great",
                         "beast"]

    public static func numbers(in s: String) -> [Double] {
        guard let re = try? NSRegularExpression(pattern: #"\d[\d,]*(?:\.\d+)?"#) else { return [] }
        let ns = s as NSString
        return re.matches(in: s, range: NSRange(location: 0, length: ns.length)).compactMap {
            Double(ns.substring(with: $0.range).replacingOccurrences(of: ",", with: ""))
        }
    }

    public static func isGrounded(_ candidate: String, against fact: String, maxWords: Int = 32) -> Bool {
        let words = candidate.split(whereSeparator: \.isWhitespace).count
        guard words > 0, words <= maxWords else { return false }
        let allowed = numbers(in: fact)
        for n in numbers(in: candidate) where !allowed.contains(where: { abs($0 - n) < 0.051 }) {
            return false
        }
        let lowered = candidate.lowercased()
        return !banned.contains { lowered.contains($0) }
    }
}
