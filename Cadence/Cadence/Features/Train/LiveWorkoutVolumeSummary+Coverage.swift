import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

extension LiveWorkoutVolumeSummary {
    var coverageSummary: MuscleCoverageSummary {
        let direct = coverageMode == .planned
            ? displayedState.planned : displayedState.current
        return MuscleCoverageSummaryPresenter.make(mode: coverageMode,
                                                    directVolume: direct,
                                                    supportingVolume: [:])
    }

    @ViewBuilder
    func coverageMarker(for group: MuscleGroup) -> some View {
        let rowSummary = coverageSummary.rows.first { $0.group == group }
        Capsule()
            .fill(rowSummary?.mintOrCyan == .cyan ? Color(red: 0.42, green: 0.78, blue: 1.0) : CadenceTheme.accent)
            .frame(width: 3)
            .accessibilityHidden(true)
    }
}
