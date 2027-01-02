import SwiftUI
import Charts
import Accessibility
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Fast, local-only controls for the Strength over time chart. The expensive
/// history projection is prepared by TrainingProgressView; changing this menu
/// only filters already-materialized series and never touches SwiftData.
struct ProgressStrengthChartView: View {
    let data: StrengthProgressChartData
    let unit: MeasurementUnitPreference
    @Binding var selectedNames: Set<String>
    let onAddLift: (String) -> Void
    @State private var selectedDate: Date?
    @State private var showInfo = false
    @Environment(AppSettings.self) private var settings

    /// The individual lifts the user has charted. The aggregate total is never
    /// taken from the precomputed data; it is recomputed from exactly these.
    private var chartedLiftSeries: [E1RMSeries] {
        data.allSeries.filter {
            $0.exercise != StrengthProgress.totalSeriesName && selectedNames.contains($0.exercise)
        }
    }

    /// The three canonical powerlifting lifts, independent of which individual
    /// lines the user has checked. A total is only meaningful when all three
    /// exist, and it must never silently include an accessory lift.
    private var powerliftingLifts: [E1RMSeries] {
        let canonical: Set<String> = ["Bench Press", "Back Squat", "Barbell Squat", "Deadlift"]
        return data.allSeries.filter { canonical.contains($0.exercise) }
    }

    private var hasPowerliftingTotal: Bool {
        let names = Set(powerliftingLifts.map(\.exercise))
        let hasSquat = names.contains("Back Squat") || names.contains("Barbell Squat")
        return names.contains("Bench Press") && hasSquat && names.contains("Deadlift")
    }

    private var selectedSeries: [E1RMSeries] {
        var series = chartedLiftSeries
        if selectedNames.contains(StrengthProgress.totalSeriesName), hasPowerliftingTotal {
            let total = StrengthProgress.totalSeries(from: powerliftingLifts)
            if !total.points.isEmpty { series.append(total) }
        }
        return series
    }

    /// Lines need two weekly points to have a direction. One-point lifts still
    /// appear in the table so the session is acknowledged, but they do not get a
    /// fake "flat" trend or a lone line on the chart.
    private var chartedForChart: [E1RMSeries] {
        selectedSeries.filter { $0.points.count >= 2 }
    }

    /// Total is displayed from the same rounded components the table shows, so
    /// 101 + 163 can never render beside 265.
    private func currentValue(for series: E1RMSeries) -> Double {
        guard series.exercise == StrengthProgress.totalSeriesName else {
            return series.current
        }
        return powerliftingLifts
            .map { WorkoutMath.display($0.current, in: unit).rounded() }
            .reduce(0, +)
    }

    private var defaultNames: Set<String> { ProgressStrengthSelection.defaultNames }

    private var customNames: [String] {
        data.exerciseNames.filter { !defaultNames.contains($0) }
    }

    /// Default choices include the canonical lifts even when the 12-week window
    /// has no sessions for them. That is what lets a user remove Deadlift after
    /// adding Snatch and Clean & Jerk instead of being stuck on
    /// "Deadlift · no sessions yet".
    private var pickerDefaultNames: [String] {
        ProgressStrengthSelection.pickerNames(defaults: defaultNames,
                                              available: data.exerciseNames,
                                              empty: data.emptyLifts)
    }

    var body: some View {
        content
            .sheet(isPresented: $showInfo) { infoSheet }
    }

    @ViewBuilder
    private var content: some View {
        if data.allSeries.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                liftHeader
                Text("Log a few weeks of working sets and your estimated-1RM trend appears here. e1RM is projected from the weight and reps of your heaviest sets.")
                    .font(CadenceType.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            liftHeader
            if chartedForChart.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Not enough sessions for a trend",
                          systemImage: "chart.line.uptrend.xyaxis")
                        .font(CadenceType.bodySemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                    Text("Log one more session for a lift to see its direction. A single point is not a trend.")
                        .font(CadenceType.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: 110, alignment: .leading)
                .accessibilityIdentifier("progress.strength.needMoreSessions")
            } else {
                Chart {
                    ForEach(chartedForChart) { series in
                        ForEach(series.points) { point in
                            LineMark(x: .value("Week", point.weekStart),
                                     y: .value("e1RM", WorkoutMath.display(point.e1rm, in: unit)))
                                .foregroundStyle(by: .value("Lift", series.exercise))
                                .interpolationMethod(.linear)
                            PointMark(x: .value("Week", point.weekStart),
                                      y: .value("e1RM", WorkoutMath.display(point.e1rm, in: unit)))
                                .foregroundStyle(by: .value("Lift", series.exercise))
                                .symbolSize(series.points.last?.id == point.id ? 65 : 28)
                                .annotation(position: .top, spacing: 3) {
                                    if series.points.last?.id == point.id {
                                        Text(Format.weight(point.e1rm, unit: unit, decimals: 0))
                                            .font(CadenceType.captionSemibold)
                                            .foregroundStyle(.primary)
                                    }
                                }
                        }
                    }
                }
                .chartForegroundStyleScale(range: [CadenceTheme.accent, CadenceTheme.link,
                                                    CadenceTheme.attention, .purple])
                .chartLegend(.hidden)
                .chartXSelection(value: $selectedDate)
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 175)
                .accessibilityChartDescriptor(ProgressChartAccessibility(data: chartedForChart,
                                                                          unit: unit))
                .accessibilityElement()
                .accessibilityLabel("Estimated 1RM trend, last 12 weeks")
                .accessibilityValue(accessibilitySummary)
            }

            if let selectionText {
                Text(selectionText)
                    .font(CadenceType.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            VStack(spacing: 5) {
                HStack(spacing: 8) {
                    Text("Lift").frame(maxWidth: .infinity, alignment: .leading)
                    Text("e1RM").frame(minWidth: 88, alignment: .trailing)
                    Text("Trend").frame(minWidth: 82, alignment: .trailing)
                }
                .font(CadenceType.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityHidden(true)
                ForEach(selectedSeries) { series in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(seriesColor(for: series.exercise))
                            .frame(width: 8, height: 8)
                            .accessibilityHidden(true)
                        Text(displayName(for: series.exercise))
                            .font(CadenceType.body)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(series.points.isEmpty
                             ? "—"
                             : Format.weight(currentValue(for: series), unit: unit, decimals: 0))
                            .font(CadenceType.bodySemibold)
                            .monospacedDigit()
                            .frame(minWidth: 88, alignment: .trailing)
                        trendTag(series.trend, delta: series.delta, sessions: series.points.count)
                            .frame(minWidth: 82, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(displayName(for: series.exercise)): \(Format.weight(currentValue(for: series), unit: unit, decimals: 0)), \(trendLabel(series.trend, delta: series.delta, sessions: series.points.count))")
                }
            }
            .padding(.top, 8)

            ForEach(data.emptyLifts.filter { selectedNames.contains($0) }, id: \.self) { name in
                HStack(spacing: 8) {
                    Image(systemName: "circle.dashed")
                        .foregroundStyle(CadenceTheme.attentionText)
                    Text("\(name.localizedExerciseName) · no sessions yet")
                        .foregroundStyle(CadenceTheme.textSecondary)
                    Spacer()
                    Button("Add") { onAddLift(name) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(CadenceTheme.link)
                    Button {
                        selectedNames.remove(name)
                    } label: {
                        Image(systemName: "xmark.circle")
                            .font(CadenceType.bodySemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(name.localizedExerciseName) from Lifts")
                    .accessibilityIdentifier("progress.strength.remove.\(name.lowercased().replacingOccurrences(of: " ", with: "-"))")
                }
                .frame(minHeight: 44)
            }
        }
    }

    private var liftPicker: some View {
        Menu {
            Section("Default lifts") {
                ForEach(pickerDefaultNames, id: \.self) { name in
                    toggleButton(name)
                }
            }
            if !customNames.isEmpty {
                Section("Custom lifts") {
                    ForEach(customNames, id: \.self) { name in
                        toggleButton(name)
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text("Lifts")
                Image(systemName: "chevron.down")
                    .font(CadenceType.captionSemibold)
            }
            .font(CadenceType.bodySemibold)
            .foregroundStyle(.tint)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .cadenceStableMenu()
        .accessibilityLabel("Choose lifts to chart")
        .accessibilityHint("Select one or more default or custom lifts")
        .accessibilityIdentifier("progress.strength.liftPicker")
    }

    /// Icon-only picker on the left, method details behind one info button on
    /// the right. The explanation and citation no longer take card space.
    private var liftHeader: some View {
        HStack(spacing: 8) {
            liftPicker
            Spacer(minLength: 0)
            Button { showInfo = true } label: {
                Image(systemName: "info.circle")
                    .font(CadenceType.bodySemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("About estimated 1RM trends")
            .accessibilityIdentifier("progress.strength.info")
        }
    }

    private var infoSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Estimated 1RM trends use the \(settings.formula.displayName) formula selected in Settings, over the last 12 weeks.")
                        .font(CadenceType.body)
                        .fixedSize(horizontal: false, vertical: true)
                    CitationLink(citation: CitationRegistry.oneRMEstimation, compact: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .navigationTitle("Estimated 1RM")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { showInfo = false }
                }
            }
        }
    }

    @ViewBuilder
    private func toggleButton(_ name: String) -> some View {
        Button {
            if selectedNames.contains(name) {
                selectedNames.remove(name)
            } else {
                selectedNames.insert(name)
            }
        } label: {
            if selectedNames.contains(name) {
                Label(displayName(for: name), systemImage: "checkmark")
            } else {
                Text(displayName(for: name))
            }
        }
        .accessibilityIdentifier("progress.strength.lift.\(name.lowercased().replacingOccurrences(of: " ", with: "-"))")
    }

    private var accessibilitySummary: String {
        let names = selectedSeries.map { displayName(for: $0.exercise) }
        return names.isEmpty ? String(localized: "No lifts selected.") : names.joined(separator: ", ")
    }

    private var selectionText: String? {
        guard let selectedDate else { return nil }
        let points = selectedSeries.flatMap { series in
            series.points.map { (series.exercise, $0) }
        }
        guard let nearest = points.min(by: {
            abs($0.1.weekStart.timeIntervalSince(selectedDate)) < abs($1.1.weekStart.timeIntervalSince(selectedDate))
        }) else { return nil }
        return "\(displayName(for: nearest.0)) · \(nearest.1.weekStart.formatted(date: .abbreviated, time: .omitted)) · \(Format.weight(nearest.1.e1rm, unit: unit, decimals: 0))"
    }

    private func trendLabel(_ trend: TrendDirection, delta: Double, sessions: Int) -> String {
        guard sessions >= 2 else { return String(localized: "1 session") }
        return ProgressPresenter.trendLabel(trend, delta: delta, unit: unit)
    }

    @ViewBuilder
    private func trendTag(_ trend: TrendDirection, delta: Double, sessions: Int) -> some View {
        if sessions < 2 {
            Label("1 session", systemImage: "clock")
                .font(CadenceType.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
        } else {
            switch trend {
        case .rising:
            Label("+" + Format.weight(abs(delta), unit: unit, decimals: 0), systemImage: "arrow.up.right")
                .font(CadenceType.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
        case .declining:
            Label("−" + Format.weight(abs(delta), unit: unit, decimals: 0), systemImage: "arrow.down.right")
                .font(CadenceType.caption)
                .foregroundStyle(CadenceTheme.attentionText)
        case .flat:
            Label("flat", systemImage: "minus")
                .font(CadenceType.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
            }
        }
    }
}

private struct ProgressChartAccessibility: AXChartDescriptorRepresentable {
    let data: [E1RMSeries]
    let unit: MeasurementUnitPreference

    func makeChartDescriptor() -> AXChartDescriptor {
        let categories = data.flatMap { $0.points.map { $0.weekStart.formatted(date: .abbreviated, time: .omitted) } }
        let values = data.flatMap { $0.points.map { WorkoutMath.display($0.e1rm, in: unit) } }
        let lower = max(0, (values.min() ?? 0) * 0.9)
        let upper = max(lower + 1, (values.max() ?? 1) * 1.1)
        let xAxis = AXCategoricalDataAxisDescriptor(title: String(localized: "Week"), categoryOrder: categories)
        let yAxis = AXNumericDataAxisDescriptor(title: String(localized: "Estimated 1RM"),
                                                 range: lower...upper,
                                                 gridlinePositions: [],
                                                 valueDescriptionProvider: { value in
                                                     Format.weight(value, unit: unit)
                                                 })
        let series = data.map { item in
            let name = item.exercise == StrengthProgress.totalSeriesName
                ? String(localized: "Total")
                : item.exercise.localizedExerciseName
            return AXDataSeriesDescriptor(name: name, isContinuous: true,
                                   dataPoints: item.points.map { point in
                                       AXDataPoint(x: point.weekStart.formatted(date: .abbreviated,
                                                                                  time: .omitted),
                                                   y: WorkoutMath.display(point.e1rm, in: unit))
                                   })
        }
        return AXChartDescriptor(title: String(localized: "Estimated 1RM trend"),
                                 summary: ProgressPresenter.strengthTrendSummary(series: data,
                                                                                   unit: unit),
                                 xAxis: xAxis, yAxis: yAxis, series: series)
    }
}
