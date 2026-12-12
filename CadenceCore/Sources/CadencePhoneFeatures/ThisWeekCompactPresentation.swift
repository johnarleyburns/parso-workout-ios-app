import Foundation
import CadenceWorkoutFeatures

/// The compact This Week band: a smaller gauge on the left, three left-justified
/// rows on the right. Values reuse the ring's own display text ("12/16 sets").
public enum ThisWeekLegendKind: String, Equatable, Sendable {
    case strength
    case cardio
    case yoga
}

public struct ThisWeekLegendRow: Equatable, Sendable, Identifiable {
    public let kind: ThisWeekLegendKind
    /// Full display text ("48/192 sets"), retained for accessibility and tests.
    public let value: String
    /// The number alone ("48/192").
    public let amountText: String
    /// The unit alone, lowercased ("sets" / "min" / "muscles"). Both SETS and
    /// MIN render fully uppercase at the same subheadline size as the row labels.
    public let unitText: String
    /// Optional second line under the value. The compact This Week panel uses
    /// it for the "More…" affordance instead of a misleading status caption.
    public let captionText: String?
    /// The ring's own absolute band. The value text is tinted with this role,
    /// while the label stays neutral white.
    public let tintRole: WeeklySetTintRole
    /// Cardio needs the palette's rose/amber/mint/emerald variants rather than
    /// the strength red/yellow/lime/forest variants for the same role.
    public let isCardio: Bool
    /// Yoga uses its own violet scale.
    public let isYoga: Bool

    public init(kind: ThisWeekLegendKind, value: String, amountText: String,
                unitText: String, captionText: String?, tintRole: WeeklySetTintRole,
                isCardio: Bool, isYoga: Bool = false) {
        self.kind = kind
        self.value = value
        self.amountText = amountText
        self.unitText = unitText
        self.captionText = captionText
        self.tintRole = tintRole
        self.isCardio = isCardio
        self.isYoga = isYoga
    }

    public var id: String { kind.rawValue }
    public var accessibilityIdentifier: String { "home.thisWeek.\(kind.rawValue)" }
}

public enum ThisWeekCompactPresentation {
    /// Deliberately much smaller than the previous 148 pt full-size gauge.
    public static let ringDiameter: Double = 96

    public static func rows(from display: WeeklyIntentDisplay) -> [ThisWeekLegendRow] {
        let strength = split(display.strengthRing.valueText)
        let cardio = split(display.cardioRing.valueText)
        let yoga = split(display.yogaRing.valueText)
        return [ThisWeekLegendRow(kind: .strength,
                                  value: display.strengthRing.valueText,
                                  amountText: strength.amount,
                                  unitText: strength.unit,
                                  captionText: nil,
                                  tintRole: display.strengthRing.tintRole,
                                  isCardio: false),
                ThisWeekLegendRow(kind: .cardio,
                                  value: display.cardioRing.valueText,
                                  amountText: cardio.amount,
                                  unitText: cardio.unit,
                                  captionText: nil,
                                  tintRole: display.cardioRing.tintRole,
                                  isCardio: true),
                ThisWeekLegendRow(kind: .yoga,
                                  value: display.yogaRing.valueText,
                                  amountText: yoga.amount,
                                  unitText: yoga.unit,
                                  captionText: nil,
                                  tintRole: display.yogaRing.tintRole,
                                  isCardio: false,
                                  isYoga: true)]
    }

    /// The ring text is "<number> <unit>" ("48/192 sets"). Split once at the
    /// final space so the view can size and case the unit independently.
    private static func split(_ valueText: String) -> (amount: String, unit: String) {
        guard let space = valueText.lastIndex(of: " ") else {
            return (valueText, "")
        }
        return (String(valueText[..<space]),
                String(valueText[valueText.index(after: space)...]))
    }
}
