import Foundation

/// One private, on-device coaching message. The app supplies only facts that
/// are already visible on screen; Apple's Foundation Model writes the message.
/// There is no canned or preloaded coaching copy.
public enum CoachSaysSurface: String, Codable, Sendable {
    case week
    case plan
    case strength
    case cardio
    case summary
    case progress
}

/// A deterministic, already-verified highlight shown above the generated copy.
/// PRs use the gold trophy treatment; the top lift uses a neutral chart glyph.
/// Keeping this outside the model guarantees the critical fact and its exercise
/// name are always visible, even while the model is loading or unavailable.
public struct CoachSaysHighlight: Equatable, Sendable {
    public enum Kind: String, Sendable {
        case personalRecord
        case topLift
    }

    public let text: String
    public let kind: Kind

    public init(text: String, kind: Kind) {
        self.text = text
        self.kind = kind
    }
}

public struct CoachSaysContext: Equatable, Sendable {
    public let surface: CoachSaysSurface
    /// Short factual lines the model may use. Never include health identifiers,
    /// free-form notes, or anything that is not already visible on screen.
    public let facts: [String]
    /// Verified item surfaced above the generated copy (PR or top lift).
    public let highlight: CoachSaysHighlight?
    /// Changes the refresh cadence without putting volatile seconds in the prompt.
    public let refreshKey: String
    /// Live screens include elapsed time in their facts, which changes every
    /// second. Their refresh key already decides when a new message is due, so
    /// they opt out of hashing the volatile facts into the cache/task identity.
    public let cacheKeyUsesFacts: Bool

    public init(surface: CoachSaysSurface, facts: [String],
                highlight: CoachSaysHighlight? = nil,
                refreshKey: String = "",
                cacheKeyUsesFacts: Bool = true) {
        self.surface = surface
        self.facts = Array(facts
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .prefix(18))
        self.highlight = highlight
        self.refreshKey = refreshKey
        self.cacheKeyUsesFacts = cacheKeyUsesFacts
    }

    public var cacheKey: String {
        var parts = ["coach-says", surface.rawValue, refreshKey]
        if cacheKeyUsesFacts { parts.append(contentsOf: facts) }
        return parts.joined(separator: "|")
    }
}

/// Shared layout contract for every Coach says surface. The card always reserves
/// this many lines, including while the model is loading, so the page never
/// reflows when the text arrives.
public enum CoachSaysPreviewMetrics {
    public static let lineLimit = 4
}

public enum CoachSaysComposer {
    /// The card shows two lines; the tap-through sheet shows the rest.
    public static let maximumLength = 420
    /// The app waits this long for the on-device model before saying it is
    /// unavailable. It never substitutes canned coaching copy.
    public static let generationTimeout: Duration = .seconds(12)

    public static func prompt(for context: CoachSaysContext) -> String {
        let lines = [
            "You are Cladiron's private on-device coach.",
            "Write 1-2 concise sentences. Be direct, useful, and specific to this screen.",
            "Use only facts explicitly supplied below. Never invent, estimate, infer, or extrapolate numbers, exercise names, performance, trends, causes, or goals.",
            "Every number in your response must appear in the supplied facts. Preserve the exact value and unit.",
            "Do not repeat the screen title or merely paraphrase a status count.",
            "Do not add generic praise, motivational slogans, filler, or advice unrelated to the user's current screen.",
            "Give a next action only when the facts support a clear action. Never invent a target to make the response sound actionable.",
            "Do not include a heading, label, markdown, bullets, emoji, or the words 'Coach says'.",
            "Do not provide medical advice, diagnosis, treatment, or guaranteed outcomes.",
            "Maximum length: \(maximumLength) characters.",
            "SCREEN-SPECIFIC TASK:",
            surfaceInstruction(context.surface),
            "Facts:",
        ] + context.facts.map { "- \($0)" } + [
            "Return only the coaching message."
        ]
        return lines.joined(separator: "\n")
    }

    /// The weekly session-count fact. Sunday is the last training day of the
    /// Monday-based week, so "1 day left" and "1 session planned today" are the
    /// same session — never subtract today from the count.
    public static func sessionsRemainingFact(plannedRemaining: Int,
                                             includesToday: Bool) -> String {
        let count = max(0, plannedRemaining)
        let prefix = includesToday
            ? "Sessions remaining this week (plan; today is included):"
            : "Sessions remaining this week (plan):"
        if count == 1 {
            return "\(prefix) 1 session."
        }
        return "\(prefix) \(count) sessions."
    }

    /// Reject generic output and numeric claims that are not grounded in the
    /// facts supplied for this particular screen. A sentence with no digits is
    /// allowed when it demonstrably reuses this screen's facts; the old
    /// digit-only gate turned good copy into "unavailable" on sparse screens.
    public static func isSpecific(_ text: String,
                                  facts: [String],
                                  surface: CoachSaysSurface? = nil) -> Bool {
        let lowered = text.lowercased()
        guard CoachTextGuard.isGrounded(text,
                                        against: facts.joined(separator: " "),
                                        maxWords: 80) else { return false }

        let responseWords = meaningfulWords(in: text)
        let factWords = meaningfulWords(in: facts.joined(separator: " "))
        guard responseWords.intersection(factWords).count >= 2 else { return false }

        if contradictsSessionsRemaining(lowered, facts: facts) { return false }

        if surface == .summary {
            let wrongTense = ["next phase", "next set", "next exercise", "keep going",
                              "continue the workout", "complete the next"]
            if wrongTense.contains(where: { lowered.contains($0) }) { return false }
        }
        return true
    }

    /// A model that reports "0 sessions left" while the fact says one remains
    /// is wrong, even though both digits appear somewhere in the fact bundle.
    static func contradictsSessionsRemaining(_ lowered: String, facts: [String]) -> Bool {
        guard let expected = sessionsRemainingValue(in: facts) else { return false }
        if expected > 0,
           lowered.contains("0 sessions") || lowered.contains("zero sessions")
            || lowered.contains("no sessions") {
            return true
        }
        // Reject a numeric session count that disagrees with the supplied fact.
        for number in numericTokens(in: lowered) where number != expected {
            if lowered.contains("\(number) session") { return true }
        }
        return false
    }

    private static func sessionsRemainingValue(in facts: [String]) -> Int? {
        for fact in facts {
            guard let range = fact.range(of: "Sessions remaining this week") else { continue }
            let tail = fact[range.upperBound...]
            for token in numericTokens(in: String(tail)) {
                return token
            }
        }
        return nil
    }

    private static func numericTokens(in text: String) -> [Int] {
        text.split { !$0.isNumber }.compactMap { Int($0) }
    }

    public static func sanitized(_ text: String) -> String {
        var stripped = text
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "*", with: "")
            .replacingOccurrences(of: "#", with: "")
            .replacingOccurrences(of: "`", with: "")
        // The app supplies the title. Generated copy must never repeat it.
        stripped = stripped.replacingOccurrences(
            of: #"(?i)\bcoach\s+says\s*[:\-–—]?\s*"#,
            with: "",
            options: .regularExpression)
        let collapsed = stripped
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"'“”‘’"))
        guard collapsed.count > maximumLength else { return collapsed }
        let end = collapsed.index(collapsed.startIndex, offsetBy: maximumLength - 1)
        return String(collapsed[..<end]).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }

    private static func meaningfulWords(in text: String) -> Set<String> {
        let ignored: Set<String> = [
            "about", "after", "again", "also", "and", "are", "before", "been",
            "being", "between", "both", "could", "each", "from", "have", "into",
            "just", "more", "most", "next", "only", "onto", "over", "same",
            "some", "than", "that", "the", "their", "then", "there", "these",
            "this", "those", "through", "with", "your"
        ]
        return Set(text.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
            .filter { $0.count >= 4 && !ignored.contains($0) })
    }

    private static func surfaceInstruction(_ surface: CoachSaysSurface) -> String {
        switch surface {
        case .week:
            return """
            This is the weekly dashboard. Help the user decide what matters for the remainder of this training week.
            If the facts include a new personal record, your first sentence must celebrate it and name the exercise and its weight and reps.
            Otherwise prioritize a positive progress trend or completed training highlight when one exists.
            Relate that progress to the remaining planned sessions or a weekly target only when those facts are present.
            The session count already includes today: never subtract today from it and never say zero sessions left when the fact says one remains.
            If there is no meaningful progress highlight, identify the most useful remaining planned workout or target.
            Do not list every metric, lead with a zero, or frame a normal early-week shortfall as failure.
            """
        case .plan:
            return """
            This is the workout-plan editor. Evaluate the plan as a whole, not as a workout in progress.
            Identify one useful feature of the exercise selection, training balance, or prescription.
            When the facts support it, refer to specific exercises and explain how their prescribed sets, reps, or loads fit together.
            Mention the stated rationale only if it directly explains the plan.
            Do not tell the user to perform a next set, report completed-workout progress, or invent a weakness in the plan.
            """
        case .strength:
            return """
            This is the live strength-workout screen. Coach the user's immediate next action.
            If a current exercise and next prescribed set are supplied, name that exercise and the prescribed reps/load.
            If a previous set on that exercise is supplied, briefly use it to put the next set in context.
            If another exercise is next, mention it only when the current exercise has no pending sets.
            If all planned exercises are complete, clearly say the planned work is finished and that the user can add an exercise or stop.
            If no sets have been logged, orient the user to the first planned exercise without pretending a set was completed.
            Never discuss weekly goals, future training plans, or exercises absent from these facts.
            """
        case .cardio:
            return """
            This is a live cardio workout. Focus on the current activity and the user's present stage.
            Use the current elapsed time and the most relevant available live measure: distance, pace, round, phase, laps, or remaining time.
            Give a simple immediate cue for the current phase or next interval only when the supplied facts identify one.
            Do not turn elapsed time into a performance judgment, invent a pace target, or discuss strength training.
            """
        case .summary:
            return """
            This is the completed-workout summary. Reflect on what actually happened in this session.
            If the facts include a new personal record, your first sentence must celebrate it and name the exercise and its weight and reps.
            Otherwise select the most meaningful recorded result, such as a notable lift, set, total volume, distance, pace, or completed interval result.
            Whenever you mention a lift's weight, reps, or top set, name the exercise it belongs to.
            Explain why that result stands out only when the facts support the explanation.
            A next-session suggestion is allowed only if an explicit target or comparison in the facts supports it.
            Do not give live-workout instructions, tell the user to complete another set or phase, or claim improvement without comparison data.
            """
        case .progress:
            return """
            This is the Progress screen. Interpret the specific progress measure shown in this section.
            Identify the relevant lift, streak, test, personal record, or intensity measure and describe its direction only when comparison data establishes that direction.
            Give one practical next step related to this specific measure when the facts support one.
            Never describe a trend from a single measurement, infer a cause, compare unrelated metrics, or lead with a raw zero.
            """
        }
    }
}
