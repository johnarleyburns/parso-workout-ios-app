import CadenceFeatures
import Foundation

/// Health measures distance on the Watch, but it can miss a ride or lag badly.
/// The route steps in only when Health clearly has too little.
public enum WatchDistanceSource {
    public static func resolve(health: Double, route: Double) -> Double {
        guard route >= 200 else { return max(0, health) }
        return health < route * 0.7 ? route : health
    }
}
