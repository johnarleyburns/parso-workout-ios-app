import CadenceFeatures
import Foundation

/// Shared phone/Watch RGB values. Strength uses warm reds and lime/forest greens;
/// cardio uses rose, amber and mint/emerald, preserving each progress band.
public enum WeeklyActivityPalette {
    public struct RGB: Equatable, Sendable {
        public let red: Double
        public let green: Double
        public let blue: Double

        /// The same hue with at least 4.5:1 contrast on white.
        public var legibleOnLight: RGB {
            var rgb = self
            while 1.05 / (rgb.luminance + 0.05) < 4.5 {
                rgb = RGB(red: rgb.red * 0.97, green: rgb.green * 0.97, blue: rgb.blue * 0.97)
            }
            return rgb
        }

        /// The same hue with at least 4.5:1 contrast on the dark card.
        public var legibleOnDark: RGB {
            var rgb = self
            while (rgb.luminance + 0.05) / (0.012 + 0.05) < 4.5 {
                rgb = RGB(red: rgb.red + (1 - rgb.red) * 0.05, green: rgb.green + (1 - rgb.green) * 0.05,
                          blue: rgb.blue + (1 - rgb.blue) * 0.05)
            }
            return rgb
        }

        public var luminance: Double {
            func linear(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
        }
    }

    public static func color(_ role: WeeklySetTintRole, cardio: Bool) -> RGB {
        switch (role, cardio) {
        case (.red, false): RGB(red: 0.95, green: 0.20, blue: 0.12)
        case (.red, true): RGB(red: 0.95, green: 0.32, blue: 0.52)
        case (.yellow, false): RGB(red: 1.00, green: 0.88, blue: 0.12)
        case (.yellow, true): RGB(red: 0.96, green: 0.65, blue: 0.08)
        case (.lightGreen, false): RGB(red: 0.67, green: 0.88, blue: 0.30)
        case (.lightGreen, true): RGB(red: 0.38, green: 0.88, blue: 0.68)
        case (.green, false): RGB(red: 0.18, green: 0.58, blue: 0.16)
        case (.green, true): RGB(red: 0.04, green: 0.65, blue: 0.43)
        }
    }

    /// Yoga uses a violet scale so its ring is distinct from strength's warm
    /// reds and cardio's rose/amber/mint.
    public static func yoga(_ role: WeeklySetTintRole) -> RGB {
        switch role {
        case .red: RGB(red: 0.55, green: 0.34, blue: 0.72)
        case .yellow: RGB(red: 0.65, green: 0.43, blue: 0.90)
        case .lightGreen: RGB(red: 0.53, green: 0.35, blue: 0.94)
        case .green: RGB(red: 0.39, green: 0.22, blue: 0.80)
        }
    }
}
