import Foundation

/// Dark-first design tokens for the iPhone/iPad redesign (SPEC §3).
///
/// The values live in the headless feature module so token identity and text
/// contrast are covered by `swift test`; `CadenceTheme` bridges each role to a
/// SwiftUI `Color`. The light appearance keeps the app's existing appearance
/// support with contrast-safe equivalents.
public struct CadenceDesignTokenColors: Equatable, Sendable {
    public let background: CadenceRGB
    public let card: CadenceRGB
    public let elevated: CadenceRGB
    public let secondaryText: CadenceRGB
    public let strength: CadenceRGB
    public let cardio: CadenceRGB
    public let yoga: CadenceRGB
    public let time: CadenceRGB
    public let heartRate: CadenceRGB
    public let pace: CadenceRGB
    public let distance: CadenceRGB
    public let warning: CadenceRGB
    public let destructive: CadenceRGB
}

public enum CadenceDesignTokens {
    public static let dark = CadenceDesignTokenColors(
        background: CadenceRGB(hex: 0x000000),
        card: CadenceRGB(hex: 0x1C1C1E),
        elevated: CadenceRGB(hex: 0x2C2C2E),
        secondaryText: CadenceRGB(hex: 0xA1A1A8),
        strength: CadenceRGB(hex: 0x3DDC84),
        cardio: CadenceRGB(hex: 0xFF5C8A),
        yoga: CadenceRGB(hex: 0xA78BFA),
        time: CadenceRGB(hex: 0xF6D743),
        heartRate: CadenceRGB(hex: 0xFF7A7A),
        pace: CadenceRGB(hex: 0x6FD3F5),
        distance: CadenceRGB(hex: 0xC7F36B),
        warning: CadenceRGB(hex: 0xFFB454),
        destructive: CadenceRGB(hex: 0xFF6B6B))

    public static let light = CadenceDesignTokenColors(
        background: CadenceRGB(hex: 0xF2F2F7),
        card: CadenceRGB(hex: 0xFFFFFF),
        elevated: CadenceRGB(hex: 0xE8E8ED),
        secondaryText: CadenceRGB(hex: 0x4A4A4F),
        strength: CadenceRGB(hex: 0x0B6B3A),
        cardio: CadenceRGB(hex: 0xB3264A),
        yoga: CadenceRGB(hex: 0x5B21B6),
        time: CadenceRGB(hex: 0x7A5800),
        heartRate: CadenceRGB(hex: 0xB3261E),
        pace: CadenceRGB(hex: 0x0B657A),
        distance: CadenceRGB(hex: 0x3C5E00),
        warning: CadenceRGB(hex: 0x7A4B00),
        destructive: CadenceRGB(hex: 0xB3261E))

    public static func colors(for appearance: CadenceAppearance) -> CadenceDesignTokenColors {
        appearance == .dark ? dark : light
    }
}
