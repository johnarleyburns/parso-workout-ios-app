import SwiftUI
import Charts
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

enum StrengthSummarySheet: String, Identifiable {
    case heartRate
    case muscles
    case exercises
    case warmCool
    case intensity

    var id: String { rawValue }
}

/// Strength post-workout summary in the redesign's quiet layout (SPEC §4.6
/// `Summary`, `SumHr`, `SumMus`, `SumEx`): header, four numbers, optional
/// NEW BEST, three on-demand sheets, plus extra rows for the legacy sections.
struct StrengthSummaryRedesign: View {
    let data: WorkoutSummaryData
    let repairSession: WorkoutSession?
    var historyDetail = false

    @Environment(AppSettings.self) var settings
    @State var activeSheet: StrengthSummarySheet? = nil

    var muscleRows: [(group: MuscleGroup, sets: Double)] {
        data.volume.compactMap { group, sets in
            sets > 0 ? (group, sets) : nil
        }.sorted { lhs, rhs in
            if lhs.sets != rhs.sets { return lhs.sets > rhs.sets }
            return lhs.group.displayName.localizedCaseInsensitiveCompare(rhs.group.displayName)
                == .orderedAscending
        }
    }

    private var hrValue: String {
        guard let max = data.maxHR else { return "—" }
        return "Max \(Int(max.rounded()))"
    }

    private var musclesValue: String {
        "\(muscleRows.count) worked"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
            if historyDetail {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: data.title)
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("dayDetail.title")
                    Text(verbatim: data.date.formatted(
                        .dateTime.weekday(.wide).month(.abbreviated).day()))
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityIdentifier("dayDetail.date")
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Workout complete")
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("summary.title")
                    Text(verbatim: data.title)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if data.isLogged { LoggedTag() }
                }
            }
            metricsGrid
            if !data.personalRecords.isEmpty { newBestCard }
            primaryRows
            extraRows
            CoachSaysView(context: CoachSaysContexts.summary(data, unit: settings.unit))
            if let repairSession {
                GarminFITExportButton(session: repairSession)
            }
        }
        .frame(maxWidth: 680, alignment: .leading)
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .heartRate: heartRateSheet
            case .muscles: musclesSheet
            case .exercises: exercisesSheet
            case .warmCool: warmCoolSheet
            case .intensity: intensitySheet
            }
        }
    }

    private var metricsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)],
                  alignment: .leading, spacing: 14) {
            metricCell("Time", value: Format.duration(data.durationSec),
                       tint: CadenceTheme.time, id: "summary.duration")
            metricCell("Volume", value: data.totalVolumeKg.map {
                Format.weight($0, unit: settings.unit, decimals: 0)
            } ?? "—", tint: CadenceTheme.strength, id: "summary.metric.volume")
            metricCell("Sets", value: Format.integer(data.setCount),
                       tint: CadenceTheme.textPrimary, id: "summary.metric.sets")
            metricCell("AVG HEART RATE", value: data.avgHR.map {
                String(Int($0.rounded()))
            } ?? "—", tint: CadenceTheme.heartRate, id: "summary.metric.avgHR")
        }
    }

    func metricCell(_ title: LocalizedStringKey, value: String,
                    tint: Color, id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .textCase(.uppercase)
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
            Text(verbatim: value)
                .cadenceFont(.titleMonospaced)
                .foregroundStyle(tint)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var newBestCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("NEW BEST")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.strength)
            ForEach(data.personalRecords) { record in
                Text(verbatim: "\(record.exerciseName.localizedExerciseName) · \(WorkoutSummaryPresenter.topLabel(topKg: record.weightKg, bodyweight: record.usesBodyweight, unit: settings.unit)) × \(record.reps)")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(CadenceTheme.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CadenceTheme.strength.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
        .accessibilityIdentifier("summary.newBest")
    }

    private var primaryRows: some View {
        VStack(spacing: 0) {
            summaryRowButton(title: "Heart rate", value: hrValue,
                             identifier: "summary.row.heartRate") {
                activeSheet = .heartRate
            }
            Divider()
            summaryRowButton(title: "Muscles", value: musclesValue,
                             identifier: "summary.row.muscles") {
                activeSheet = .muscles
            }
            Divider()
            summaryRowButton(title: "Exercises", value: "\(data.exercises.count)",
                             identifier: "summary.row.exercises") {
                activeSheet = .exercises
            }
        }
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
    }

    @ViewBuilder
    private var extraRows: some View {
        if data.warmupSec > 0 || data.cooldownSec > 0 ||
            data.cardioIntensity != nil {
            VStack(spacing: 0) {
                if data.warmupSec > 0 || data.cooldownSec > 0 {
                    summaryRowButton(title: "Warm-up & Cool-down", value: nil,
                                     identifier: "summary.row.warmCool") {
                        activeSheet = .warmCool
                    }
                    if data.cardioIntensity != nil { Divider() }
                }
                if data.cardioIntensity != nil {
                    summaryRowButton(title: "Intensity", value: nil,
                                     identifier: "summary.row.intensity") {
                        activeSheet = .intensity
                    }
                }
            }
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
        }
    }

    private func summaryRowButton(title: LocalizedStringKey, value: String?,
                                  identifier: String,
                                  action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer(minLength: 8)
                if let value {
                    Text(verbatim: value)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

}
