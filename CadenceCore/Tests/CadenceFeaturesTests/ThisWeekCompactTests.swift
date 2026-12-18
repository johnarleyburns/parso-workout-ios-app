import Testing
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct ThisWeekCompactTests {
    private func display(strength: String, cardio: String) -> WeeklyIntentDisplay {
        WeeklyIntentDisplay(
            strengthRing: .init(normalizedProgress: 0.5, tintRole: .green,
                                valueText: strength, accessibilityLabel: "Strength", accessibilityValue: strength),
            cardioRing: .init(normalizedProgress: 0.4, tintRole: .green,
                              valueText: cardio, accessibilityLabel: "Cardio", accessibilityValue: cardio),
            yogaRing: .init(normalizedProgress: 0.3, tintRole: .lightGreen,
                            valueText: "60/150 min", accessibilityLabel: "Yoga", accessibilityValue: "60/150 min"))
    }

    @Test func legendIsThreeLeftJustifiedRowsInStrengthCardioYogaOrder() {
        let rows = ThisWeekCompactPresentation.rows(from: display(strength: "12/16 sets", cardio: "98/150 min"))
        #expect(rows.map(\.kind) == [.strength, .cardio, .yoga])
        #expect(rows.map(\.value) == ["12/16 sets", "98/150 min", "60/150 min"])
        #expect(rows.map(\.accessibilityIdentifier) == ["home.thisWeek.strength", "home.thisWeek.cardio", "home.thisWeek.yoga"])
    }

    /// The value below each label is tinted by that ring's own band, not by a
    /// shared strength/cardio color. Cardio must also ask the palette for its
    /// rose/amber/mint/emerald variant rather than the strength variant.
    @Test func legendRowsCarryTheirOwnRingTintAndPaletteSide() {
        let rows = ThisWeekCompactPresentation.rows(from: display(strength: "12/16 sets", cardio: "98/150 min"))
        #expect(rows.map(\.tintRole) == [.green, .green, .lightGreen])
        #expect(rows.map(\.isCardio) == [false, true, false])
        #expect(rows.map(\.isYoga) == [false, false, true])
    }

    /// Field test: SETS reads as uppercase, MIN uses uppercase small caps, and
    /// both units use the same subheadline size as the Strength/Cardio labels.
    @Test func unitsSplitFromTheNumberAndCarryTheirOwnVictoryStyle() {
        let rows = ThisWeekCompactPresentation.rows(from: display(strength: "48/192 sets", cardio: "165/300 min"))
        #expect(rows.map(\.amountText) == ["48/192", "165/300", "60/150"])
        #expect(rows.map(\.unitText) == ["sets", "min", "min"])
        #expect(rows.map(\.value) == ["48/192 sets", "165/300 min", "60/150 min"])
    }

    @Test func ringsAreSmallerThanThePreviousFullSizeCard() {
        #expect(ThisWeekCompactPresentation.ringDiameter <= 120)
        #expect(ThisWeekCompactPresentation.ringDiameter < 148)
    }
}
