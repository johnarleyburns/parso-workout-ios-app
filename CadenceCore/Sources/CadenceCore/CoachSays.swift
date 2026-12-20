import Foundation

/// One private, on-device coaching message. The app supplies only facts that
/// are already visible on screen; Apple's Foundation Model writes the message.
/// There is no canned or preloaded coaching copy.
public enum CoachSaysSurface: String, Codable, Sendable {
    case week
    case homeHistory
    case observations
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
            "Avoid repeating the same key word or phrase; vary wording with natural synonyms so no time-of-day, weather, or activity word appears more than once.",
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

        if surface == .observations, inventsRemainingSessions(lowered, facts: facts) {
            return false
        }

        if surface == .homeHistory {
            let factText = facts.joined(separator: " ").lowercased()
            let weatherWords = ["rain", "rainy", "storm", "storms", "thunderstorms",
                                "snow", "snowy", "sleet", "freezing", "cold", "hot",
                                "warm", "mild", "cool", "crisp", "windy", "sunny",
                                "clear", "cloudy", "foggy", "humid"]
            for word in weatherWords where lowered.contains(word) && !factText.contains(word) {
                return false
            }
            if repeatsVocabulary(lowered) { return false }
            if contradictsTimeOfDay(lowered, facts: facts) { return false }
        }

        if surface == .summary {
            let wrongTense = ["next phase", "next set", "next exercise", "keep going",
                              "continue the workout", "complete the next"]
            if wrongTense.contains(where: { lowered.contains($0) }) { return false }
        }
        return true
    }

    /// Home summarises Observations only. A plan-shaped sentence such as
    /// "7 sessions remain" is still wrong even when the number happens to
    /// appear in an observation, because the app does not plan sessions/week.
    static func inventsRemainingSessions(_ lowered: String, facts: [String]) -> Bool {
        let factText = facts.joined(separator: " ").lowercased()
        for phrase in ["sessions remain", "sessions left", "training days left",
                       "days left this week"] where lowered.contains(phrase)
            && !factText.contains(phrase) {
            return true
        }
        return false
    }

    /// Home supplies both the current time of day and the user's typical
    /// workout time from history. When those buckets differ, a sentence must
    /// not lump them together (for example "This afternoon, 34 recent sessions
    /// occurred in the evening").
    static func contradictsTimeOfDay(_ lowered: String, facts: [String]) -> Bool {
        let buckets = ["morning", "afternoon", "evening", "night"]
        var current: String?
        var typical: String?
        for fact in facts {
            let line = fact.lowercased()
            if let range = line.range(of: "current time of day:") {
                let value = line[range.upperBound...]
                current = buckets.first { value.contains($0) }
            }
            if let range = line.range(of: "typical workout time from history:") {
                let value = line[range.upperBound...]
                // The fact may explain what the typical time is NOT (for
                // example "not the current afternoon"), so only inspect the
                // leading bucket before any parenthetical clarification.
                let leading = value.split(separator: "(", maxSplits: 1,
                                          omittingEmptySubsequences: false).first
                    .map(String.init) ?? String(value)
                typical = buckets.first { leading.contains($0) }
            }
        }
        guard let current, let typical, current != typical else { return false }
        let sentences = lowered.split(whereSeparator: { ".!?\n".contains($0) })
        for raw in sentences {
            let sentence = String(raw)
            let mentionsCurrent = sentence.contains(current)
            let mentionsTypical = sentence.contains(typical)
            if mentionsCurrent && mentionsTypical { return true }
            if mentionsCurrent
                && (sentence.contains("recent sessions")
                    || sentence.contains("recent workouts")
                    || sentence.contains("recent activity")) {
                return true
            }
            if mentionsTypical
                && (sentence.contains("right now")
                    || sentence.contains("currently")
                    || sentence.contains("this \(typical)")) {
                return true
            }
        }
        return false
    }

    /// Rejects copy that leans on the same content word three or more times
    /// (for example "morning" in all three clauses of a Home sentence).
    static func repeatsVocabulary(_ lowered: String, limit: Int = 2) -> Bool {
        let ignored: Set<String> = [
            "about", "after", "again", "also", "and", "are", "before", "been",
            "being", "between", "both", "could", "each", "from", "have", "into",
            "just", "more", "most", "next", "only", "onto", "over", "same",
            "some", "than", "that", "the", "their", "then", "there", "these",
            "this", "those", "through", "with", "your"
        ]
        var counts: [String: Int] = [:]
        for word in lowered.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
            .filter({ $0.count >= 4 && !ignored.contains($0) }) {
            counts[word, default: 0] += 1
            if counts[word, default: 0] > limit { return true }
        }
        return false
    }

    /// A grounded, deterministic sentence built only from the screen's own
    /// facts. Shown immediately so Coach says never reads as unavailable when
    /// the on-device model is missing, busy, or times out; the model may still
    /// replace it with a grounded reword.
    public static func deterministicText(for context: CoachSaysContext) -> String {
        var selected: [String] = []
        for raw in context.facts {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let lower = trimmed.lowercased()
            if lower.hasPrefix("status:") { continue }
            if lower.contains("do not give") || lower.contains("invite the user")
                || lower.contains("encourage one") || lower.contains("encourage the user") {
                continue
            }
            var cleaned = trimmed
            for prefix in ["TOP HIGHLIGHT — ", "Observation — "] where cleaned.hasPrefix(prefix) {
                cleaned = String(cleaned.dropFirst(prefix.count))
            }
            guard !cleaned.isEmpty else { continue }
            if selected.contains(where: { $0.caseInsensitiveCompare(cleaned) == .orderedSame }) {
                continue
            }
            selected.append(cleaned)
            if selected.count == 3 { break }
        }
        guard !selected.isEmpty else { return "" }
        return sanitized(selected.joined(separator: " "))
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
            Relate that progress to a weekly target only when those facts are present.
            Never state how many sessions remain or how many training days are left: the app does not plan sessions per week.
            If there is no meaningful progress highlight, identify the most useful target.
            Do not list every metric, lead with a zero, or frame a normal early-week shortfall as failure.
            """
        case .homeHistory:
            return """
            This is the phone Home screen. Use ONLY the workout history, time-of-day, local weather, scheduled-today, and recommendation facts supplied below.
            If the facts are for THIS WEEK, summarize this week's strength, cardio, and yoga history.
            If the facts are for LAST WEEK and say this week has no workouts yet, summarize last week and encourage one session this week.
            If there is no history for either week, invite the user to start a strength, cardio, or yoga session.
            When the facts include scheduled workouts today, mention the scheduled workout by name and time; do not invent a schedule that is not supplied.
            When the facts include current time of day, typical workout time from history, local weather, or a recommended next workout, weave in only the supplied context naturally. For example, call it a cool crisp morning jog only when morning, cool or crisp, and running/outdoor facts are supplied; do not repeat the time word later.
            Current time of day and typical workout time from history may differ. Never merge them into one claim: never say recent workouts or sessions happened at the current time of day, and never place the current time and typical time in the same sentence as if they described the same workout timing. Mention the history count only with the typical workout time.
            Use varied wording and synonyms rather than repeating the same time-of-day, weather, or activity word; say "morning" at most once and do not echo it in every clause.
            Never invent or estimate temperature, weather, time of day, workout timing, or a workout not in these facts.
            Never mention Observations, readiness, plans, schedules, sessions remaining, or metrics that are not in these facts.
            Do not add generic praise or a second topic.
            """
        case .observations:
            return """
            This is the phone Home screen. The ONLY source material is the current Observations supplied below.
            Write one short summary of those Observations. Use their titles and messages; do not add a second topic.
            State only what the Observations state. Do not mention workouts completed, sessions remaining, training days left, weekly plans, schedules, or any metric that is not in an Observation.
            Never say how many sessions remain: the app does not plan sessions per week.
            Do not add motivation, generic praise, advice, or a next action that is not already in the Observations.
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
