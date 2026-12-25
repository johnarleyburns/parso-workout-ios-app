import SwiftUI
import UIKit
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The small semantic palette shared by the iPhone surfaces. Keeping roles
/// here makes it difficult for a screen to invent a one-off card or action
/// color and gives light/dark mode the same hierarchy.
enum CadenceTheme {
    /// AccentColor contains light, dark, and high-contrast variants. Using the
    /// named color keeps system controls and custom surfaces in sync.
    static let accent = Color("AccentColor")
    /// Source-compatible alias while the remaining screens migrate.
    static let link = accent

    private static func semantic(_ keyPath: KeyPath<CadenceSemanticColors, CadenceRGB>) -> Color {
        Color(uiColor: UIColor { traits in
            let colors = traits.userInterfaceStyle == .dark
                ? CadenceSemanticPalette.dark : CadenceSemanticPalette.light
            let rgb = colors[keyPath: keyPath]
            return UIColor(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        })
    }

    private static func designToken(
        _ keyPath: KeyPath<CadenceDesignTokenColors, CadenceRGB>) -> Color {
        Color(uiColor: UIColor { traits in
            let colors = CadenceDesignTokens.colors(
                for: traits.userInterfaceStyle == .dark ? .dark : .light)
            let rgb = colors[keyPath: keyPath]
            return UIColor(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        })
    }

    // MARK: Redesign tokens (SPEC §3)

    /// Screen canvas (#000000 dark / grouped light).
    static let background = designToken(\.background)
    /// Grouped rows and cards (#1C1C1E dark).
    static let card = designToken(\.card)
    /// Sheet rows, pressed controls and dividers (#2C2C2E dark).
    static let elevated = designToken(\.elevated)
    static let pressed = elevated
    static let strength = designToken(\.strength)
    static let cardio = designToken(\.cardio)
    static let time = designToken(\.time)
    static let heartRate = designToken(\.heartRate)
    static let pace = designToken(\.pace)
    static let distance = designToken(\.distance)
    /// Alias for the redesign's secondary-text role.
    static let secondaryText = designToken(\.secondaryText)

    // MARK: Redesign geometry (§3)

    static let heroRadius: CGFloat = 28
    static let groupedCardRadius: CGFloat = 24
    static let primaryButtonHeight: CGFloat = 60
    static let circleButtonDiameter: CGFloat = 44
    static let sheetTopRadius: CGFloat = 32
    static let sheetGrabberWidth: CGFloat = 38
    static let sheetGrabberHeight: CGFloat = 5
    static let chipHeight: CGFloat = 40
    static let sectionLabelTracking: CGFloat = 1.04

    // Contrast-tested semantic text and surfaces. These replace ad-hoc
    // `.white`/`.red`/hard-coded greys on custom controls.
    static let textPrimary = semantic(\.primary)
    /// Accent for text/links on a normal surface. Distinct from the brighter
    /// asset fill so light-mode text clears 4.5:1.
    static let accentText = semantic(\.accent)
    static let textSecondary = semantic(\.secondary)
    static let textTertiary = semantic(\.tertiary)
    static let destructive = semantic(\.destructive)
    static let warning = semantic(\.warning)
    static let success = semantic(\.success)
    static let yoga = semantic(\.yoga)
    static let surface = semantic(\.surface)
    static let groupedSurface = semantic(\.groupedSurface)
    static let raisedSurface = semantic(\.raisedSurface)
    static let separator = Color(.separator)

    /// Ink on the accent fill. The stock accent is a medium green in light mode
    /// and a bright green in dark mode, so black wins in both normal appearances;
    /// Increase Contrast's darker light accent needs white.
    static let onAccent = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark { return .black }
        return traits.accessibilityContrast == .high ? .white : .black
    })
    /// Ink on the strength fill, which is a dark green in light mode.
    static let onStrength = adaptive(light: .white, dark: .black)
    static let attention = Color.orange
    static let positive = Color.green
    static let accentSoft = adaptive(
        light: UIColor(red: 0.894, green: 0.969, blue: 0.925, alpha: 1),
        dark: UIColor(red: 0.043, green: 0.141, blue: 0.098, alpha: 1))
    static let partner = adaptive(
        light: UIColor(red: 0, green: 0.357, blue: 0.580, alpha: 1),
        dark: UIColor(red: 0.416, green: 0.784, blue: 1.0, alpha: 1))
    static let warmUp = adaptive(
        light: UIColor(red: 0.584, green: 0.286, blue: 0, alpha: 1),
        dark: UIColor(red: 1.0, green: 0.678, blue: 0.251, alpha: 1))
    static let workout = adaptive(
        light: UIColor(red: 0.725, green: 0.133, blue: 0.255, alpha: 1),
        dark: UIColor(red: 1.0, green: 0.396, blue: 0.467, alpha: 1))
    static let yogaSoft = adaptive(
        light: UIColor(red: 0.463, green: 0.235, blue: 0.647, alpha: 1),
        dark: UIColor(red: 0.812, green: 0.588, blue: 1.0, alpha: 1))
    static let achievement = Color(red: 0.95, green: 0.66, blue: 0.23)
    /// Text-safe aliases. The bright chart/PR fills above do not clear 4.5:1
    /// on white, so foreground copy uses these darker roles instead.
    static let achievementText = warning
    static let attentionText = warning
    static let positiveText = success
    /// Muscle-coverage is a single-hue sequential ramp on a neutral zero, not a
    /// red/yellow/mint/green rainbow. Zero means "no data", not "error"; more
    /// sets means more saturated green. The top step distinguishes the
    /// above-12-set state the weekly rows already call out.
    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
    static let muscleZero = adaptive(
        light: UIColor(white: 0.84, alpha: 1),
        dark: UIColor(white: 0.30, alpha: 1))
    static let muscleBelow = adaptive(
        light: UIColor(red: 0.75, green: 0.89, blue: 0.75, alpha: 1),
        dark: UIColor(red: 0.24, green: 0.42, blue: 0.27, alpha: 1))
    static let muscleBuilding = adaptive(
        light: UIColor(red: 0.50, green: 0.77, blue: 0.54, alpha: 1),
        dark: UIColor(red: 0.31, green: 0.60, blue: 0.37, alpha: 1))
    static let muscleProductive = adaptive(
        light: UIColor(red: 0.18, green: 0.55, blue: 0.31, alpha: 1),
        dark: UIColor(red: 0.39, green: 0.79, blue: 0.49, alpha: 1))
    static let muscleAbove = adaptive(
        light: UIColor(red: 0.08, green: 0.36, blue: 0.20, alpha: 1),
        dark: UIColor(red: 0.56, green: 0.89, blue: 0.64, alpha: 1))

    static func muscleFill(for sets: Double) -> Color {
        switch sets {
        case ..<0.001: return muscleZero
        case ..<WeeklySetProgress.minimum: return muscleBelow
        case ..<WeeklySetProgress.productive: return muscleBuilding
        case ...WeeklySetProgress.maximum: return muscleProductive
        default: return muscleAbove
        }
    }
    /// Cards use the redesign card surface; the root uses groupedSurface.
    static let cardBackground = card
    /// Kept for source compatibility with the pre-redesign hero card; the
    /// redesign uses one surface and a semantic accent stroke, never a gradient.
    static let heroFill = card
    static let heroStroke = accent.opacity(0.45)

    // MARK: Shared geometry roles (§2)
    static let pagePaddingCompact: CGFloat = 16
    static let pagePaddingRegular: CGFloat = 24
    static let pageTopInset: CGFloat = 12
    static let sectionSpacing: CGFloat = 20
    static let pageBottomInset: CGFloat = 16
    static let cardRadius: CGFloat = 16
    static let cardInset: CGFloat = 16
    static let cardContentGap: CGFloat = 8
    static let cardSpacing: CGFloat = 12
    static let rowMinHeight: CGFloat = 52
    static let rowVerticalPadding: CGFloat = 12
    static let rowIconColumn: CGFloat = 24
    static let rowGap: CGFloat = 12
    static let rowTextGap: CGFloat = 4
    static let chipVisualHeight: CGFloat = 32
    static let chipTapHeight: CGFloat = 44
    static let chipHorizontalInset: CGFloat = 12
    static let chipGap: CGFloat = 8
    static let actionMinHeight: CGFloat = 50
    static let actionHorizontalPadding: CGFloat = 16
    static let hitTarget: CGFloat = 44
    static let bottomBarVerticalPadding: CGFloat = 12
    static let bottomBarGap: CGFloat = 8
    static let bottomBarContentClearance: CGFloat = 16

    /// Text-safe weekly role. The ring keeps its bright fill, but labels and
    /// values use this darker role so yellow never sits on white at 1.5:1.
    static func weeklyTextTint(_ role: WeeklySetTintRole) -> Color {
        switch role {
        case .red: destructive
        case .yellow: warning
        case .lightGreen: success
        case .green: accentText
        }
    }

    /// The shared weekly red/yellow/green scale (`WeeklySetTintRole`). System
    /// colors keep their dark-mode and Increase Contrast variants.
    static func weeklyTint(_ role: WeeklySetTintRole) -> Color {
        switch role {
        case .red: .red
        case .yellow: .yellow
        case .lightGreen: Color(red: 0.56, green: 0.85, blue: 0.40)
        case .green: Color(red: 0.10, green: 0.55, blue: 0.22)
        }
    }
}

/// SwiftUI bridge for the shared weekly RGB palette, so This Week's value text
/// and its ring are guaranteed to use the exact same tint.
enum WeeklyActivityTint {
    static func color(_ role: WeeklySetTintRole, cardio: Bool) -> Color {
        let rgb = WeeklyActivityPalette.color(role, cardio: cardio)
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    static func yoga(_ role: WeeklySetTintRole) -> Color {
        let rgb = WeeklyActivityPalette.yoga(role)
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}

enum CadenceCardRole {
    case standard
    case hero
}

/// Shared motion token: emphasis is ease-out 0.16 s and is removed when the
/// caller observes Reduce Motion.
enum CadenceMotion {
    static let emphasis: Animation = .easeOut(duration: 0.16)
}

extension View {
    /// One card contract: continuous 16 pt radius, 16 pt inset, 8 pt content
    /// gap. Cards never sit on nested card backgrounds.
    func cadenceCard(_ role: CadenceCardRole = .standard, inset: CGFloat = CadenceTheme.cardInset) -> some View {
        let shape = RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous)
        return self
            .padding(inset)
            .background(CadenceTheme.cardBackground, in: shape)
            .overlay {
                if role == .hero {
                    shape.stroke(CadenceTheme.heroStroke, lineWidth: 1)
                }
            }
    }
}
