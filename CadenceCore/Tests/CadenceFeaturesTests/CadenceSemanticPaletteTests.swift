import Testing
import CadencePhoneFeatures

struct CadenceSemanticPaletteTests {
    @Test func everySemanticForegroundPairPassesWCAGAAInBothAppearances() {
        for appearance in CadenceAppearance.allCases {
            for item in CadenceSemanticPalette.pairs(for: appearance) {
                #expect(item.pair.contrastRatio >= 4.5,
                        "\(appearance.rawValue) \(item.name) contrast \(item.pair.contrastRatio)")
            }
        }
    }

    @Test func contrastMathRejectsWhiteOnTheDefaultDarkAccent() {
        let colors = CadenceSemanticPalette.dark
        let whiteOnAccent = CadenceContrastPair(
            "white/darkAccent",
            foreground: CadenceRGB(hex: 0xFFFFFF),
            background: colors.accent)
        #expect(!whiteOnAccent.passesNormalTextAA)
        #expect(whiteOnAccent.contrastRatio < 2)
    }

    @Test func paletteContainsTheRequiredFilledActionPairs() {
        for appearance in CadenceAppearance.allCases {
            let names = Set(CadenceSemanticPalette.pairs(for: appearance).map(\.name))
            for required in ["onAccent/fill", "onDestructive/fill", "onWarning/fill",
                             "onSuccess/fill", "onYoga/fill"] {
                #expect(names.contains(required), "\(appearance.rawValue) missing \(required)")
            }
        }
    }
}
