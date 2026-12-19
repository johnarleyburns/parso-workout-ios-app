import Foundation

/// Formatting rules for the Watch heart-zone time bars. The compact Watch face
/// shows raw whole minutes only — no unit, colon, or seconds — so the value
/// stays inside the face beside the graph.
public enum WatchZoneBreakdownPresentation {
    public static func rawMinutes(seconds: TimeInterval) -> Int {
        max(0, Int((max(0, seconds) / 60).rounded()))
    }

    public static func label(seconds: TimeInterval) -> String {
        String(rawMinutes(seconds: seconds))
    }
}
