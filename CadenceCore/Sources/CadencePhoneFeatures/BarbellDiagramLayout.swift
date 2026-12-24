import CadenceCore
import CadenceFeatures
import Foundation

/// Geometry of the loaded-barbell picture: a thin shaft in the middle, a thicker
/// sleeve at each end, and the same plates on both, heaviest against the collar.
public struct BarbellDiagramLayout: Equatable, Sendable {
    public enum Tone: Equatable, Sendable { case heavy, medium, light }

    public struct Plate: Equatable, Sendable {
        /// Fraction of the largest plate's diameter.
        public let diameter: Double
        public let thickness: Double
        public let tone: Tone
    }

    public static let gap = 2.0
    public static let maximumThickness = 16.0
    /// Share of the width given to each sleeve.
    public static let sleeveShare = 0.36

    /// Plates on the right sleeve, from the collar outward.
    public let right: [Plate]
    /// Plates on the left sleeve in reading order: outermost first.
    public var left: [Plate] { right.reversed() }
    public let sleeveWidth: Double

    public init(perSide: [Double], unit: MeasurementUnitPreference, width: Double) {
        sleeveWidth = max(0, width * Self.sleeveShare)
        let plates = perSide.sorted(by: >)
        // A little bare sleeve always shows past the last plate.
        let room = max(0, sleeveWidth * 0.86 - Self.gap * Double(plates.count))
        let thickness = plates.isEmpty ? 0 : min(Self.maximumThickness, room / Double(plates.count))
        right = plates.map { weight in
            let kg = unit == .pounds ? weight / 2.2046226218487757 : weight
            // Full-size plates share one diameter, as real ones do.
            let diameter: Double
            let tone: Tone
            switch kg {
            case 20...: (diameter, tone) = (1, .heavy)
            case 14..<20: (diameter, tone) = (0.86, .heavy)
            case 9..<14: (diameter, tone) = (0.7, .medium)
            case 4..<9: (diameter, tone) = (0.52, .light)
            case 2..<4: (diameter, tone) = (0.4, .light)
            default: (diameter, tone) = (0.32, .light)
            }
            return Plate(diameter: diameter, thickness: kg < 9 ? thickness * 0.7 : thickness, tone: tone)
        }
    }
}
