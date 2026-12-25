import CadenceCore
import CadenceFeatures
import Foundation

public extension Format {
    /// Distance in the person's unit.
    static func distance(_ meters: Double,
                         unit: DistanceUnitPreference = DistanceFormat.storedUnit()) -> String {
        DistanceFormat.distance(meters, unit: unit)
    }
}
