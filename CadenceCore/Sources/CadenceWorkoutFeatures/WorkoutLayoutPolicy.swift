import CadenceFeatures
import CadenceCore
import Foundation

/// Pure geometry and ordering policy for the Watch live-workout surfaces.
/// Views measure the proposed size after system chrome and map these decisions
/// to SwiftUI; no SwiftUI or device lookups live in the package.
public enum WorkoutLayoutPolicy {
    /// Three equal bottom-action positions require at least 140 pt after the
    /// screen margins and inter-button gaps. Narrower rows split adjustments
    /// and the primary action onto two rows.
    public enum ActionRowLayout: Equatable, Sendable {
        case single
        case split
    }

    /// Pinned actions need at least 88 pt of remaining body height; below that
    /// the actions join the end of the same vertical scroll.
    public enum ActionPlacement: Equatable, Sendable {
        case pinned
        case scroll
    }

    public enum MetricRole: Equatable, Sendable {
        case display44
        case display36
        case display30
        case title
        case wrapped
    }

    public struct MetricWidths: Equatable, Sendable {
        public let display44: Double
        public let display36: Double
        public let display30: Double
        public let title: Double
        public let wrapped: Double

        public init(display44: Double, display36: Double, display30: Double,
                    title: Double, wrapped: Double) {
            self.display44 = display44
            self.display36 = display36
            self.display30 = display30
            self.title = title
            self.wrapped = wrapped
        }
    }

    public struct MetricParts: Equatable, Sendable {
        public let value: String
        public let unit: String

        public init(value: String, unit: String) {
            self.value = value
            self.unit = unit
        }

        /// Complete spoken/visual text, never a shortened substring.
        public var text: String { unit.isEmpty ? value : "\(value) \(unit)" }
    }

    public static let minimumTripleActionWidth: Double = 140
    public static let minimumPinnedBodyHeight: Double = 88

    public static func actionRowLayout(innerWidth: Double) -> ActionRowLayout {
        innerWidth >= minimumTripleActionWidth ? .single : .split
    }

    public static func actionPlacement(remainingBodyHeight: Double) -> ActionPlacement {
        remainingBodyHeight >= minimumPinnedBodyHeight ? .pinned : .scroll
    }

    /// Chooses the largest display candidate whose *measured* fully formatted
    /// value-and-unit width fits. Exact fit wins; 1 pt over moves to the next
    /// candidate. The final candidate always wraps.
    public static func metricRole(availableWidth: Double, measured: MetricWidths) -> MetricRole {
        if measured.display44 <= availableWidth { return .display44 }
        if measured.display36 <= availableWidth { return .display36 }
        if measured.display30 <= availableWidth { return .display30 }
        if measured.title <= availableWidth { return .title }
        return .wrapped
    }

    /// Splits an already-localized formatted measurement into its complete
    /// value and unit. Time values keep their colons and have no unit.
    public static func splitMetric(_ formatted: String) -> MetricParts {
        let trimmed = formatted.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let lastSpace = trimmed.lastIndex(of: " ") else {
            return MetricParts(value: trimmed, unit: "")
        }
        let value = String(trimmed[..<lastSpace]).trimmingCharacters(in: .whitespaces)
        let unit = String(trimmed[trimmed.index(after: lastSpace)...]).trimmingCharacters(in: .whitespaces)
        return MetricParts(value: value, unit: unit)
    }

    /// Unknown or unavailable pulse is an em dash, never an invented zero.
    public static func pulseText(_ bpm: Double?) -> String {
        guard let bpm, bpm.isFinite, bpm > 0 else { return "—" }
        return "\(Int(bpm.rounded()))"
    }

    public static func pulseParts(_ bpm: Double?) -> MetricParts {
        MetricParts(value: pulseText(bpm), unit: "BPM")
    }

    /// Laps are an independent counter and keep their complete numeric value.
    public static func lapParts(_ laps: Int) -> MetricParts {
        MetricParts(value: "\(max(0, laps))", unit: "laps")
    }

    public static func fullMetricText(_ formatted: String) -> String {
        splitMetric(formatted).text
    }

    /// Wrap long values at the number/unit boundary first, then at time
    /// separators, without dropping precision or digits.
    public static func wrappedLines(for formatted: String) -> [String] {
        let parts = splitMetric(formatted)
        if !parts.unit.isEmpty && formatted.contains(" ") {
            return [parts.value, parts.unit]
        }
        if parts.value.contains(":") {
            return parts.value.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        }
        return [parts.text]
    }
}

/// Ordering/selection policy for the Watch set card's header and draft fields.
public enum WatchSetEntryPolicy {
    public enum Ordinal: Equatable, Sendable {
        case planned(current: Int, total: Int)
        case completed(Int)
    }

    public static func ordinal(completedWorkingSets: Int, plannedWorkingSets: Int,
                               hasKnownTarget: Bool) -> Ordinal? {
        let completed = max(0, completedWorkingSets)
        if hasKnownTarget, plannedWorkingSets > 0 {
            return .planned(current: min(plannedWorkingSets, completed + 1),
                            total: plannedWorkingSets)
        }
        return completed > 0 ? .completed(completed) : nil
    }

    public static func initialFocus(isLoadAvailable: Bool) -> WatchSetCardField {
        isLoadAvailable ? .weight : .reps
    }

    public static func clampedWeight(_ value: Double,
                                     to range: ClosedRange<Double>) -> Double {
        min(range.upperBound, max(range.lowerBound, value))
    }

    public static func clampedReps(_ value: Int,
                                   to range: ClosedRange<Int> = 1...100) -> Int {
        min(range.upperBound, max(range.lowerBound, value))
    }

    /// The lifter chip sits beside the name only for a real multi-person
    /// roster and only when both fit; otherwise it moves to the next row.
    public static func lifterChipBesideName(performerCount: Int, fits: Bool) -> Bool {
        performerCount > 1 && fits
    }

    /// Never invents a partner label for a solo session.
    public static func lifterText(performerCount: Int, currentName: String,
                                  isOwner: Bool) -> String? {
        guard performerCount > 1 else { return nil }
        return isOwner ? "Me" : currentName
    }
}

/// Single-dispatch gate for a pending set submission. The view calls `begin`
/// from both touch and gesture paths; only the first accepted call may dispatch.
@MainActor
public final class SetSubmissionGate {
    public private(set) var isPending = false
    public init() {}

    public func begin() -> Bool {
        guard !isPending else { return false }
        isPending = true
        return true
    }

    public func finish() {
        isPending = false
    }
}
