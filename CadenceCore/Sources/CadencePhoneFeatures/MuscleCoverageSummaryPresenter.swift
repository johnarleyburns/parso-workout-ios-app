import CadenceCore
import Foundation

public enum StrengthCoverageMode: String, Equatable, Sendable {
    case planned
    case trained
}

public enum MuscleCoverageDisplayRole: String, Equatable, Sendable {
    case direct
    case supporting
    case unclassified
}

public enum MuscleCoverageTintRole: String, Equatable, Sendable {
    case mint
    case cyan
}

public struct MuscleCoverageSummaryRow: Equatable, Sendable, Identifiable {
    public let id: String
    public let group: MuscleGroup?
    public let name: String
    public let role: MuscleCoverageDisplayRole
    public let directVolume: Double
    public let supportingVolume: Double
    public let displaySupportingVolume: Double
    public let totalArithmeticVolume: Double

    public var mintOrCyan: MuscleCoverageTintRole {
        role == .supporting ? .cyan : .mint
    }
}

public struct MuscleCoverageSummary: Equatable, Sendable {
    public let mode: StrengthCoverageMode
    public let rows: [MuscleCoverageSummaryRow]
    public let unclassifiedMovements: [String]
    public let totalArithmeticVolume: Double
}

/// Presentation-only arithmetic for Planned and Trained muscle coverage.
/// Direct groups keep mint; supporting-only groups use cyan. Display subtracts
/// direct volume from supporting volume when a group has both roles, while the
/// original total arithmetic remains available unchanged.
public enum MuscleCoverageSummaryPresenter {
    public static func make(mode: StrengthCoverageMode,
                            directVolume: [MuscleGroup: Double],
                            supportingVolume: [MuscleGroup: Double],
                            unclassifiedMovements: [String] = []) -> MuscleCoverageSummary {
        var rows: [MuscleCoverageSummaryRow] = []
        var total = 0.0
        for group in MuscleGroup.canonicalOrder {
            let direct = max(0, directVolume[group] ?? 0)
            let supporting = max(0, supportingVolume[group] ?? 0)
            guard direct > 0 || supporting > 0 else { continue }
            let role: MuscleCoverageDisplayRole = direct > 0 ? .direct : .supporting
            let displaySupporting = direct > 0 ? max(0, supporting - direct) : supporting
            let arithmetic = direct + supporting
            total += arithmetic
            rows.append(MuscleCoverageSummaryRow(
                id: group.rawValue,
                group: group,
                name: group.displayName,
                role: role,
                directVolume: direct,
                supportingVolume: supporting,
                displaySupportingVolume: displaySupporting,
                totalArithmeticVolume: arithmetic))
        }
        for movement in unclassifiedMovements {
            rows.append(MuscleCoverageSummaryRow(
                id: "unclassified.\(movement)",
                group: nil,
                name: movement,
                role: .unclassified,
                directVolume: 0,
                supportingVolume: 0,
                displaySupportingVolume: 0,
                totalArithmeticVolume: 0))
        }
        return MuscleCoverageSummary(
            mode: mode,
            rows: rows,
            unclassifiedMovements: unclassifiedMovements,
            totalArithmeticVolume: total)
    }
}
