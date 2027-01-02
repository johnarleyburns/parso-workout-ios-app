import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension HomeWeekDashboardSection {
    /// One muscle group's weekly sets. This is the resolution that answers
    /// "did I actually train my adductors this week?".
    func volumeRow(_ row: HomeDashboardState.VolumeRow) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                Text(row.displayName)
                    .font(CadenceType.caption)
                    .foregroundStyle(row.isTracked ? textTint(for: row.zone) : CadenceTheme.textSecondary)
            }
            .frame(width: 116, alignment: .leading)
            ProgressView(value: row.normalized).tint(tint(for: row.zone))
            HStack(spacing: 4) {
                Text("\(formattedSets(row.sets)) sets")
                    .font(CadenceType.captionSemibold.monospacedDigit())
                if let warning = volumeWarning(for: row) {
                    Button { volumeWarningMessage = warning } label: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(CadenceType.captionSemibold)
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Volume warning for \(row.displayName)")
                }
            }
            .frame(width: 88, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(row.displayName)
        .accessibilityValue("\(formattedSets(row.sets)) sets")
        .accessibilityHint(row.isTracked ? Text("") : Text("Not a tracked muscle group"))
        .accessibilityIdentifier("home.week.muscleGroupVolume.row.\(row.group.rawValue)")
    }

    func formattedSets(_ sets: Double) -> String {
        sets.formatted(.number.precision(.fractionLength(sets.rounded() == sets ? 0 : 1)))
    }

    func volumeWarning(for row: HomeDashboardState.VolumeRow) -> String? {
        switch row.zone {
        case .belowMinimum:
            let remaining = max(0, WeeklySetProgress.minimum - row.sets)
            return String(localized: "\(row.displayName) is \(formattedSets(remaining)) sets below the current minimum. You can add work if that fits your recovery and plan.")
        case .aboveMaximum:
            return String(localized: "\(row.displayName) is above the 12-set maximum for this week. Consider reducing volume or allowing more recovery before adding more work.")
        case .building, .productive:
            return nil
        }
    }

    /// The same meaning as `tint(for:)` in colors that are readable as text.
    private func textTint(for zone: WeeklySetZone) -> Color {
        switch zone.tintRole {
        case .red: return CadenceTheme.destructive
        case .yellow: return CadenceTheme.attentionText
        case .lightGreen, .green: return CadenceTheme.positiveText
        }
    }

    func tint(for zone: WeeklySetZone) -> Color {
        switch zone.tintRole {
        case .red: return .red
        case .yellow: return .yellow
        case .lightGreen: return CadenceTheme.weeklyTint(.lightGreen)
        case .green: return .green
        }
    }
}
