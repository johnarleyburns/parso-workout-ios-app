import Foundation

/// One short, local coaching message. The app composes the factual context and
/// a deterministic fallback; Apple's on-device Foundation Model may rewrite the
/// fallback into a warmer two-line message when available.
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
    /// Always-safe copy used when Foundation Models is unavailable, disabled,
    /// still loading, or returns unusable text.
    public let fallback: String
    /// Changes the refresh cadence without putting volatile seconds in the prompt.
    public let refreshKey: String

    public init(surface: CoachSaysSurface, facts: [String], fallback: String,
                refreshKey: String = "") {
        self.surface = surface
        self.facts = facts.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        self.fallback = CoachSaysComposer.sanitized(fallback)
        self.refreshKey = refreshKey
    }

    public var cacheKey: String {
        (["coach-says", surface.rawValue, refreshKey] + facts).joined(separator: "|")
    }
}

public enum CoachSaysComposer {
    public static let maximumLength = 190

    public static func prompt(for context: CoachSaysContext) -> String {
        var lines = [
            "You are Cladiron, a calm, encouraging strength and cardio coach.",
            "Write two short sentences of plain text for the app's \"Coach says\" message.",
            "Be specific to the facts. Encourage the next useful action and note progress or a PR only when the facts say so.",
            "Do not invent numbers, exercises, injuries, or medical advice. Do not diagnose or promise results.",
            "Return plain text only. No markdown, bullets, emoji, quotation marks, or labels.",
            "Keep it under \(maximumLength) characters.",
            surfaceInstruction(context.surface),
            "Facts:",
        ]
        lines.append(contentsOf: context.facts.map { "- \($0)" })
        lines.append("Return only the two-sentence message.")
        return lines.joined(separator: "\n")
    }

    public static func sanitized(_ text: String) -> String {
        let stripped = text
            .replacingOccurrences(of: "*", with: "")
            .replacingOccurrences(of: "#", with: "")
            .replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
        let collapsed = stripped
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard collapsed.count > maximumLength else { return collapsed }
        let end = collapsed.index(collapsed.startIndex, offsetBy: maximumLength - 1)
        return String(collapsed[..<end]).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }

    private static func surfaceInstruction(_ surface: CoachSaysSurface) -> String {
        switch surface {
        case .week:
            return "Summarize this week's progress so far and encourage completing the week's remaining work."
        case .plan:
            return "Explain why this workout is a good next session in two encouraging sentences."
        case .strength:
            return "React to the current strength set. Encourage the next set and mention progress or a PR only if stated."
        case .cardio:
            return "React to the current cardio effort. Encourage pace, remaining time, or remaining rounds as stated."
        case .summary:
            return "Close the completed workout with specific progress acknowledgement and recovery encouragement."
        }
    }
}
