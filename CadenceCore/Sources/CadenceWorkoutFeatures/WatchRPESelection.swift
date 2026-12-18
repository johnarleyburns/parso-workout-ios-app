import CadenceFeatures
import Foundation

/// Foundation-only presentation/selection rules for the Watch effort picker.
public enum WatchRPESelection {
    /// Selectable integer effort values (None is represented by `nil`).
    public static let options: [Int] = Array(1...10)

    /// Applies a picker choice in the current mode. `nil` clears the effort.
    /// RPE values are stored as-is; RIR values are stored in RIR units and
    /// converted to canonical RPE through `WatchEffortMode.rpeValue(from:)`.
    public static func apply(_ choice: Int?, mode: WatchEffortMode, value: inout Double?) {
        guard let choice else {
            value = nil
            return
        }
        value = Double(min(10, max(1, choice)))
    }

    /// Switches between RIR and RPE while preserving the underlying effort.
    /// A selected RPE 8 is shown as RIR 2 after switching, and back to RPE 8.
    public static func switchMode(_ newMode: WatchEffortMode,
                                  mode: inout WatchEffortMode,
                                  value: inout Double?) {
        guard newMode != mode else { return }
        if let current = value {
            let canonical = mode.rpeValue(from: current)
            value = canonical.map { newMode == .rpe ? $0 : 10 - $0 }
        }
        mode = newMode
    }

    /// Row title for the picker: "RPE 8" or "RIR 2".
    public static func rowTitle(_ value: Int, mode: WatchEffortMode) -> String {
        "\(mode.displayName) \(value)"
    }

    /// Explains the row's meaning without mixing the two scales: RPE is the
    /// perceived exertion rating, RIR is the number of reps left in reserve.
    public static func rowSubtitle(_ value: Int, mode: WatchEffortMode) -> String {
        #if os(Linux)
        switch mode {
        case .rpe: return "\(max(0, 10 - value)) reps left"
        case .rir: return "RPE \(max(1, 10 - value))"
        }
        #else
        switch mode {
        case .rpe:
            return String(localized: "\(max(0, 10 - value)) reps left",
                          bundle: FeatureLocalization.bundle)
        case .rir:
            return String(localized: "RPE \(max(1, 10 - value))",
                          bundle: FeatureLocalization.bundle)
        }
        #endif
    }
}
