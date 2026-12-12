import Foundation

/// Appearance-resolved semantic colours for the surfaces we own. The system
/// still supplies default label colours; these tokens exist so custom pills,
/// rings, buttons, and charts have a testable WCAG contract in both
/// appearances instead of an unverified `Color.red`/`.white` pairing.
public enum CadenceAppearance: String, CaseIterable, Sendable {
    case light
    case dark
}

public struct CadenceRGB: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public init(hex: UInt32) {
        self.red = Double((hex >> 16) & 0xFF) / 255
        self.green = Double((hex >> 8) & 0xFF) / 255
        self.blue = Double(hex & 0xFF) / 255
    }

    public var relativeLuminance: Double {
        func linear(_ value: Double) -> Double {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}

public struct CadenceContrastPair: Identifiable, Sendable, Equatable {
    public let id: String
    public let foreground: CadenceRGB
    public let background: CadenceRGB

    public init(_ id: String, foreground: CadenceRGB, background: CadenceRGB) {
        self.id = id
        self.foreground = foreground
        self.background = background
    }

    /// WCAG 2.x relative-luminance contrast ratio (1...21).
    public var contrastRatio: Double {
        let high = max(foreground.relativeLuminance, background.relativeLuminance)
        let low = min(foreground.relativeLuminance, background.relativeLuminance)
        return (high + 0.05) / (low + 0.05)
    }

    /// Normal-size text requires 4.5:1 (WCAG 2.1 AA).
    public var passesNormalTextAA: Bool { contrastRatio >= 4.5 }
}

public struct CadenceSemanticColors: Sendable, Equatable {
    public let primary: CadenceRGB
    public let secondary: CadenceRGB
    public let tertiary: CadenceRGB
    /// Text-safe accent (4.5:1 on every surface).
    public let accent: CadenceRGB
    /// The stock accent fill; may be lighter than the text accent.
    public let accentFill: CadenceRGB
    /// Ink used on `accentFill`.
    public let onAccent: CadenceRGB
    public let destructive: CadenceRGB
    public let onDestructive: CadenceRGB
    public let warning: CadenceRGB
    public let onWarning: CadenceRGB
    public let success: CadenceRGB
    public let onSuccess: CadenceRGB
    public let yoga: CadenceRGB
    public let onYoga: CadenceRGB
    public let surface: CadenceRGB
    public let groupedSurface: CadenceRGB
    public let raisedSurface: CadenceRGB
    public let glassSurface: CadenceRGB

    public init(
        primary: CadenceRGB,
        secondary: CadenceRGB,
        tertiary: CadenceRGB,
        accent: CadenceRGB,
        accentFill: CadenceRGB,
        onAccent: CadenceRGB,
        destructive: CadenceRGB,
        onDestructive: CadenceRGB,
        warning: CadenceRGB,
        onWarning: CadenceRGB,
        success: CadenceRGB,
        onSuccess: CadenceRGB,
        yoga: CadenceRGB,
        onYoga: CadenceRGB,
        surface: CadenceRGB,
        groupedSurface: CadenceRGB,
        raisedSurface: CadenceRGB,
        glassSurface: CadenceRGB
    ) {
        self.primary = primary
        self.secondary = secondary
        self.tertiary = tertiary
        self.accent = accent
        self.accentFill = accentFill
        self.onAccent = onAccent
        self.destructive = destructive
        self.onDestructive = onDestructive
        self.warning = warning
        self.onWarning = onWarning
        self.success = success
        self.onSuccess = onSuccess
        self.yoga = yoga
        self.onYoga = onYoga
        self.surface = surface
        self.groupedSurface = groupedSurface
        self.raisedSurface = raisedSurface
        self.glassSurface = glassSurface
    }

    public var normalTextForegrounds: [CadenceRGB] {
        [primary, secondary, tertiary, accent, destructive, warning, success, yoga]
    }

    public var surfaces: [CadenceRGB] {
        [surface, groupedSurface, raisedSurface, glassSurface]
    }

    public var filledPairs: [CadenceContrastPair] {
        [
            CadenceContrastPair("onAccent/fill", foreground: onAccent, background: accentFill),
            CadenceContrastPair("onDestructive/destructive",
                                foreground: onDestructive, background: destructive),
            CadenceContrastPair("onWarning/warning",
                                foreground: onWarning, background: warning),
            CadenceContrastPair("onSuccess/success",
                                foreground: onSuccess, background: success),
            CadenceContrastPair("onYoga/yoga", foreground: onYoga, background: yoga)
        ]
    }

    public var allPairs: [CadenceContrastPair] {
        var pairs: [CadenceContrastPair] = []
        for (foregroundIndex, foreground) in normalTextForegrounds.enumerated() {
            for (surfaceIndex, surface) in surfaces.enumerated() {
                pairs.append(CadenceContrastPair(
                    "foreground\(foregroundIndex)/surface\(surfaceIndex)",
                    foreground: foreground,
                    background: surface))
            }
        }
        return pairs + filledPairs
    }
}

public enum CadenceSemanticPalette {
    public static let light = CadenceSemanticColors(
        primary: CadenceRGB(hex: 0x000000),
        secondary: CadenceRGB(hex: 0x4A4A4F),
        tertiary: CadenceRGB(hex: 0x5F5F64),
        accent: CadenceRGB(hex: 0x0B6B3A),
        accentFill: CadenceRGB(hex: 0x1FA35B),
        onAccent: CadenceRGB(hex: 0x000000),
        destructive: CadenceRGB(hex: 0xB3261E),
        onDestructive: CadenceRGB(hex: 0xFFFFFF),
        warning: CadenceRGB(hex: 0x7A4B00),
        onWarning: CadenceRGB(hex: 0xFFFFFF),
        success: CadenceRGB(hex: 0x1E6B34),
        onSuccess: CadenceRGB(hex: 0xFFFFFF),
        yoga: CadenceRGB(hex: 0x5B21B6),
        onYoga: CadenceRGB(hex: 0xFFFFFF),
        surface: CadenceRGB(hex: 0xFFFFFF),
        groupedSurface: CadenceRGB(hex: 0xF2F2F7),
        raisedSurface: CadenceRGB(hex: 0xFFFFFF),
        glassSurface: CadenceRGB(hex: 0xE8E8ED))

    public static let dark = CadenceSemanticColors(
        primary: CadenceRGB(hex: 0xFFFFFF),
        secondary: CadenceRGB(hex: 0xC7C7CC),
        tertiary: CadenceRGB(hex: 0x9A9AA0),
        accent: CadenceRGB(hex: 0x3DDC83),
        accentFill: CadenceRGB(hex: 0x3DDC83),
        onAccent: CadenceRGB(hex: 0x000000),
        destructive: CadenceRGB(hex: 0xFF6B6B),
        onDestructive: CadenceRGB(hex: 0x000000),
        warning: CadenceRGB(hex: 0xFFD60A),
        onWarning: CadenceRGB(hex: 0x000000),
        success: CadenceRGB(hex: 0x4CD964),
        onSuccess: CadenceRGB(hex: 0x000000),
        yoga: CadenceRGB(hex: 0xC4B5FD),
        onYoga: CadenceRGB(hex: 0x000000),
        surface: CadenceRGB(hex: 0x000000),
        groupedSurface: CadenceRGB(hex: 0x000000),
        raisedSurface: CadenceRGB(hex: 0x1C1C1E),
        glassSurface: CadenceRGB(hex: 0x2C2C2E))

    public static func colors(for appearance: CadenceAppearance) -> CadenceSemanticColors {
        appearance == .dark ? dark : light
    }

    /// Flattened pairs with stable, readable identifiers for tests and reports.
    public static func pairs(for appearance: CadenceAppearance) -> [(name: String, pair: CadenceContrastPair)] {
        let colors = colors(for: appearance)
        var result: [(String, CadenceContrastPair)] = []
        let roles: [(String, CadenceRGB)] = [
            ("primary", colors.primary),
            ("secondary", colors.secondary),
            ("tertiary", colors.tertiary),
            ("accent", colors.accent),
            ("destructive", colors.destructive),
            ("warning", colors.warning),
            ("success", colors.success),
            ("yoga", colors.yoga)
        ]
        let surfaces: [(String, CadenceRGB)] = [
            ("surface", colors.surface),
            ("grouped", colors.groupedSurface),
            ("raised", colors.raisedSurface),
            ("glass", colors.glassSurface)
        ]
        for role in roles {
            for surface in surfaces {
                result.append(("\(role.0)/\(surface.0)",
                               CadenceContrastPair("\(role.0)/\(surface.0)",
                                                   foreground: role.1,
                                                   background: surface.1)))
            }
        }
        let filled: [(String, CadenceRGB, CadenceRGB)] = [
            ("onAccent", colors.onAccent, colors.accentFill),
            ("onDestructive", colors.onDestructive, colors.destructive),
            ("onWarning", colors.onWarning, colors.warning),
            ("onSuccess", colors.onSuccess, colors.success),
            ("onYoga", colors.onYoga, colors.yoga)
        ]
        for item in filled {
            result.append(("\(item.0)/fill",
                           CadenceContrastPair("\(item.0)/fill",
                                               foreground: item.1,
                                               background: item.2)))
        }
        return result
    }
}
