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
}

public struct CoachSaysContext: Equatable, Sendable {
    public let surface: CoachSaysSurface
    /// Short factual lines the model may use. Never include health identifiers,
    /// free-form notes, or anything that is not already visible on screen.
    public let facts: [String]
    /// Changes the refresh cadence without putting volatile seconds in the prompt.
    public let refreshKey: String

    public init(surface: CoachSaysSurface, facts: [String], refreshKey: String = "") {
        self.surface = surface
        self.facts = Array(facts
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .prefix(18))
        self.refreshKey = refreshKey
    }

    public var cacheKey: String {
        (["coach-says", surface.rawValue, refreshKey] + facts).joined(separator: "|")
    }
}

public enum CoachSaysComposer {
    /// The card shows two lines; the tap-through sheet shows the rest.
    public static let maximumLength = 420
    /// The app waits this long for the on-device model before saying it is
    /// unavailable. It never substitutes canned coaching copy.
    public static let generationTimeout: Duration = .seconds(8)

    public static func prompt(for context: CoachSaysContext) -> String {
        var lines = [
            "You are Cladiron's private on-device coach.",
            "Write 2-3 sentences of specific coaching for the screen the user is looking at.",
            "Use the exact exercise names, weights, reps, sets, muscle groups, rounds, distances, and times in the facts.",
            "Every sentence must contain at least one concrete fact from the list. Never invent a number, exercise, injury, or medical claim.",
            "Give one clear next action: the exact exercise, target reps/weight, next phase, or weekly target.",
            "Do not use generic filler such as 'keep it up', 'great work', 'stay consistent', 'one session completed', or 'listen to your body'.",
            "Do not include a heading, label, quotation marks, markdown, bullets, emoji, or the words 'Coach says'.",
            "Do not provide medical advice, diagnosis, treatment, or guaranteed outcomes.",
            "Keep it under \(maximumLength) characters.",
            surfaceInstruction(context.surface),
            "Facts:",
        ]
        lines.append(contentsOf: context.facts.map { "- \($0)" })
        lines.append("Return only the coaching message.")
        return lines.joined(separator: "\n")
    }

    /// Reject generic or label-led output. A useful Coach says message names at
    /// least one number from the supplied facts and avoids canned filler.
    public static func isSpecific(_ text: String) -> Bool {
        let lowered = text.lowercased()
        guard lowered.rangeOfCharacter(from: .decimalDigits) != nil else { return false }
        let canned = [
            "keep it up", "great work", "stay consistent", "one session completed",
            "you've got this", "you’ve got this", "listen to your body",
        ]
        return !canned.contains { lowered.contains($0) }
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

    private static func surfaceInstruction(_ surface: CoachSaysSurface) -> String {
        switch surface {
        case .week:
            return "Name the most urgent weekly gap, the next planned workout if one is listed, and one exact target to close the week."
        case .plan:
            return "Name at least two actual exercises, their set/rep/load prescription, and the stated why for this workout. If no why is stated, explain the balance of the listed exercises without inventing history."
        case .strength:
            return "Answer what to do on the very next set: name the exercise, exact reps and weight, whether to repeat or add reps, and the next exercise if this one is finished. Mention a PR only if the facts say so."
        case .cardio:
            return "Name the activity, exact elapsed time, distance/pace or round/phase, and what to hold or change for the next interval or minute."
        case .summary:
            return "Analyze what actually happened: name the best lift or fastest split, the highest-volume exercise or completed rounds, and one exact next-session target. Never say only that a session was completed."
        }
    }
}
