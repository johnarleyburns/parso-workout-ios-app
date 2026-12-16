import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension WorkoutSummaryView {
    /// Time/sets/metrics come first; volume and new records appear when the
    /// workout actually carries them, never as invented zeros.
    @ViewBuilder
    var resultsSection: some View {
        if data.kind == .strength,
           (data.totalVolumeKg ?? 0) > 0 || !data.personalRecords.isEmpty {
            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                if let volume = data.totalVolumeKg, volume > 0 {
                    resultRow(String(localized: "Volume"),
                              Format.weight(volume, unit: settings.unit),
                              id: "summary.metric.volume")
                }
                if !data.personalRecords.isEmpty {
                    CadenceSectionHeader("Personal records")
                    ForEach(data.personalRecords) { record in
                        resultRow(record.exerciseName.localizedExerciseName,
                                  WorkoutSummaryPresenter.topLabel(topKg: record.weightKg,
                                                                  bodyweight: record.usesBodyweight,
                                                                  unit: settings.unit)
                                    + " × \(record.reps)",
                                  id: "summary.record.\(record.id)")
                    }
                }
            }
            .cadenceCard()
        }
    }

    private func resultRow(_ title: String, _ value: String, id: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CadenceTheme.cardContentGap) {
            Text(title)
                .font(CadenceType.body)
                .foregroundStyle(CadenceTheme.textSecondary)
            Spacer(minLength: 0)
            Text(verbatim: value)
                .font(CadenceType.bodySemibold.monospacedDigit())
                .foregroundStyle(CadenceTheme.textPrimary)
                .accessibilityIdentifier(id)
        }
    }
}
