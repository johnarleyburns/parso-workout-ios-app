import SwiftUI
import Charts
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension StrengthSummaryRedesign {
    // MARK: Heart rate sheet

    private var maxHR: Double {
        CardioIntensityProfile.resolved(
            userEnteredMaximumHR: settings.cardioMaximumHROverride,
            age: settings.userAge).maximumHR ?? CardioMath.defaultMaxHR(age: settings.userAge)
    }

    var heartRateSheet: some View {
        let trace = HeartRateTracePresenter.make(
            samples: data.hr.map { HeartRatePoint(t: $0.t, bpm: $0.bpm) },
            maxHR: maxHR)
        return StrengthSheetChrome(title: String(localized: "Heart rate")) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        metricCell("MAX", value: data.maxHR.map {
                            "\(Int($0.rounded())) bpm"
                        } ?? "—", tint: CadenceTheme.heartRate, id: "summary.hr.max")
                        metricCell("AVERAGE", value: data.avgHR.map {
                            "\(Int($0.rounded())) bpm"
                        } ?? "—", tint: CadenceTheme.heartRate, id: "summary.hr.average")
                    }
                    heartRateChart(trace)
                    Text("Dashed line is your average.")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                    if let coverage = data.hrCoveragePresentation {
                        Text(verbatim: coverage.text)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let repairSession {
                        HeartRateRepairSection(session: repairSession)
                    }
                }
                .padding(.bottom, 12)
            }
            sheetDoneButton()
        }
        .accessibilityIdentifier("summary.hr.sheet")
    }

    @ViewBuilder
    private func heartRateChart(_ trace: HeartRateTraceSummary) -> some View {
        if trace.sampleCount == 0 {
            Text("No heart-rate samples were recorded for this workout.")
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityIdentifier("summary.hrChart.empty")
        } else if let single = trace.singleSampleValue {
            Text(verbatim: single)
                .cadenceFont(.title)
                .monospacedDigit()
                .foregroundStyle(CadenceTheme.textPrimary)
                .accessibilityIdentifier("summary.hrChart.single")
        } else {
            Chart {
                ForEach(Array(trace.segments.enumerated()), id: \.offset) { index, segment in
                    ForEach(Array(segment.points.enumerated()), id: \.offset) { _, point in
                        LineMark(x: .value("Time", point.t),
                                 y: .value("BPM", point.bpm),
                                 series: .value("Segment", index))
                            .foregroundStyle(CadenceTheme.heartRate)
                            .interpolationMethod(.catmullRom)
                    }
                }
                if let average = trace.averageBPM {
                    RuleMark(y: .value("Average", average))
                        .foregroundStyle(CadenceTheme.textSecondary.opacity(0.7))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
            }
            .chartLegend(.hidden)
            .frame(minHeight: 180)
            .padding(CadenceTheme.cardInset)
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
            .accessibilityIdentifier("summary.hrChart")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Heart rate over time")
            .accessibilityValue(WorkoutSummaryPresenter.hrChartAXSummary(data.hr.map(\.bpm)))
        }
    }

    // MARK: Muscles sheet

    var musclesSheet: some View {
        StrengthSheetChrome(title: String(localized: "Muscles worked")) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    MuscleCoverageDiagram(
                        direct: Set(data.directSetsByMuscle.keys),
                        indirect: Set(data.indirectSetsByMuscle.keys),
                        height: 190)
                        .padding(CadenceTheme.cardInset)
                        .background(CadenceTheme.card,
                                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                         style: .continuous))
                        .accessibilityIdentifier("summary.muscleCoverage")
                    if !muscleRows.isEmpty {
                        let maxSets = max(muscleRows.first?.sets ?? 1, 1)
                        VStack(spacing: 0) {
                            ForEach(Array(muscleRows.enumerated()), id: \.offset) { index, row in
                                HStack(spacing: 10) {
                                    Text(verbatim: row.group.displayName)
                                        .cadenceFont(.bodyMedium)
                                        .foregroundStyle(CadenceTheme.textPrimary)
                                        .frame(minWidth: 92, alignment: .leading)
                                    ProgressView(value: row.sets, total: maxSets)
                                        .tint(CadenceTheme.strength)
                                    Text(verbatim: "\(formatSets(row.sets)) sets")
                                        .cadenceFont(.caption)
                                        .foregroundStyle(CadenceTheme.textSecondary)
                                        .multilineTextAlignment(.trailing)
                                }
                                .frame(minHeight: CadenceTheme.rowMinHeight)
                                if index < muscleRows.count - 1 { Divider() }
                            }
                        }
                        .padding(.horizontal, CadenceTheme.cardInset)
                        .background(CadenceTheme.card,
                                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                         style: .continuous))
                    }
                }
                .padding(.bottom, 12)
            }
            sheetDoneButton()
        }
        .accessibilityIdentifier("summary.muscles.sheet")
    }

    // MARK: Exercises sheet

    var exercisesSheet: some View {
        StrengthSheetChrome(title: String(localized: "Exercises")) {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(data.exercises.enumerated()), id: \.offset) { index, line in
                        exercisesRow(line)
                        if index < data.exercises.count - 1 { Divider() }
                    }
                }
                .padding(.horizontal, CadenceTheme.cardInset)
                .background(CadenceTheme.card,
                            in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                 style: .continuous))
                .padding(.bottom, 12)
            }
            if let onEdit {
                Button {
                    activeSheet = nil
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(260))
                        guard !Task.isCancelled else { return }
                        onEdit()
                    }
                } label: {
                    Text("Edit").frame(maxWidth: .infinity)
                }
                .buttonStyle(CadenceSecondaryButtonStyle(tint: CadenceTheme.strength))
                .accessibilityIdentifier("summary.exercises.edit")
            }
            sheetDoneButton()
        }
        .accessibilityIdentifier("summary.exercises.sheet")
    }

    private func exercisesRow(_ line: WorkoutSummaryData.ExerciseLine) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: line.name.localizedExerciseName)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: "\(line.setCount) sets")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: true, vertical: false)
                Text(verbatim: fullSetDetail(line))
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("summary.exercise.\(line.sourceExerciseID?.uuidString ?? line.name)")
    }

    private func fullSetDetail(_ line: WorkoutSummaryData.ExerciseLine) -> String {
        let performers = line.performers.filter { !$0.sets.isEmpty }
        if performers.isEmpty {
            return line.reps.map { "\($0) reps" }.joined(separator: " · ")
        }
        let owner = performers.first(where: \.isMe)
        if performers.count == 1, let owner {
            return owner.sets.map {
                WorkoutSummaryPresenter.setLine($0, unit: settings.unit)
                    .replacingOccurrences(of: " x ", with: " × ")
            }.joined(separator: ", ")
        }
        return performers.map { performer in
            let sets = WorkoutSummaryPresenter.performerSetsText(performer, unit: settings.unit)
                .replacingOccurrences(of: " x ", with: " × ")
            return "\(performer.name): \(sets)"
        }.joined(separator: "; ")
    }

    private func topSetText(_ line: WorkoutSummaryData.ExerciseLine) -> String {
        if let owner = line.performers.first(where: \.isMe),
           let top = owner.sets.max(by: { lhs, rhs in
               if lhs.weightKg != rhs.weightKg { return lhs.weightKg < rhs.weightKg }
               return lhs.reps < rhs.reps
           }) {
            return WorkoutSummaryPresenter.setLine(top, unit: settings.unit)
                .replacingOccurrences(of: " x ", with: " × ")
        }
        if let top = line.topSetWeightKg {
            return WorkoutSummaryPresenter.topLabel(topKg: top,
                                                    bodyweight: line.usesBodyweight,
                                                    unit: settings.unit)
        }
        return "—"
    }

    // MARK: Extra legacy sections

    var warmCoolSheet: some View {
        StrengthSheetChrome(title: String(localized: "Warm-up & Cool-down")) {
            VStack(spacing: 0) {
                if data.warmupSec > 0 {
                    intervalRow("Warm-up", Format.duration(data.warmupSec))
                    Divider()
                }
                if data.cooldownSec > 0 {
                    intervalRow("Cool-down", Format.duration(data.cooldownSec))
                }
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
            Spacer(minLength: 0)
            sheetDoneButton()
        }
        .accessibilityIdentifier("summary.warmCool.sheet")
    }

    private func intervalRow(_ title: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(title).cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
            Spacer(minLength: 8)
            Text(verbatim: value).cadenceFont(.bodySemibold).foregroundStyle(CadenceTheme.textPrimary)
        }
        .frame(minHeight: CadenceTheme.rowMinHeight)
    }

    var intensitySheet: some View {
        StrengthSheetChrome(title: String(localized: "Intensity")) {
            ScrollView {
                if let intensity = data.cardioIntensity {
                    VStack(spacing: 0) {
                        intensityRow("Actual exercise", String(localized: "\(wholeMinutes(intensity.actualDuration)) min"))
                        Divider()
                        intensityRow("Below moderate", String(localized: "\(wholeMinutes(intensity.belowModerateDuration)) min · 0 credited"))
                        Divider()
                        intensityRow("Moderate", String(localized: "\(wholeMinutes(intensity.moderateDuration)) min · \(wholeMinutes(intensity.moderateDuration)) credited"))
                        Divider()
                        intensityRow("Vigorous", String(localized: "\(wholeMinutes(intensity.vigorousDuration)) min · \(wholeMinutes(intensity.vigorousDuration * 2)) credited"))
                        if intensity.unclassifiedDuration > 0 {
                            Divider()
                            intensityRow("Unclassified", String(localized: "\(wholeMinutes(intensity.unclassifiedDuration)) min"))
                        }
                        Divider()
                        intensityRow("Guideline credit", String(localized: "\(wholeMinutes(intensity.moderateEquivalentMinutes * 60)) min"))
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .background(CadenceTheme.card,
                                in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                     style: .continuous))
                    CoachSourcesLink(citationIds: CardioIntensityPolicy.strengthCardioCitationIDs,
                                     identifier: "summary.intensity.citation")
                        .padding(.top, 8)
                }
                Spacer(minLength: 0)
            }
            sheetDoneButton()
        }
        .accessibilityIdentifier("summary.intensity.sheet")
    }

    private func intensityRow(_ title: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(title).cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
            Spacer(minLength: 8)
            Text(verbatim: value).cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .multilineTextAlignment(.trailing)
        }
        .frame(minHeight: CadenceTheme.rowMinHeight)
    }

    private func sheetDoneButton() -> some View {
        Button {
            activeSheet = nil
        } label: {
            Text("Done").frame(maxWidth: .infinity)
        }
        .buttonStyle(CadencePrimaryButtonStyle(
            tint: CadenceTheme.strength,
            minHeight: CGFloat(CadenceTheme.primaryButtonHeight),
            labelFont: CadenceType.primaryAction))
        .accessibilityIdentifier("summary.sheet.done")
    }

    private func formatSets(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }

    private func wholeMinutes(_ seconds: TimeInterval) -> String {
        String(Int((seconds / 60).rounded()))
    }
}
