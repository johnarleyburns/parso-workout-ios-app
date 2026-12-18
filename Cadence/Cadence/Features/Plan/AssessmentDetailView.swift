import SwiftUI
import SwiftData
import Charts
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// One assessment kind's screen (strength-pivot P4): the standardized protocol,
/// a "Record result" action, and — once there's history — a per-series trend
/// chart and the longitudinal log. Lift-specific kinds (e1RM / rep-max) can hold
/// several series at once (one per lift), each tracked separately.
struct AssessmentDetailView: View {
    let kind: AssessmentKind

    @Environment(AppSettings.self) private var settings
    @Query private var rows: [Assessment]
    @State private var recording = false

    init(kind: AssessmentKind) {
        self.kind = kind
        let raw = kind.rawValue
        _rows = Query(filter: #Predicate<Assessment> { $0.kind == raw },
                      sort: \Assessment.date, order: .forward)
    }

    /// Longitudinal summaries (one per series). Lift-specific kinds may yield more
    /// than one; bodyweight kinds yield at most one.
    private var summaries: [AssessmentSummary] {
        AssessmentMath.summaries(from: rows)
    }

    /// The raw results of a given series, oldest-first, for the chart + log.
    private func results(for summary: AssessmentSummary) -> [Assessment] {
        rows.filter { $0.seriesKey == summary.id }
    }

    var body: some View {
        List {
            Section("Protocol") {
                Text(kind.protocolText)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                    .accessibilityIdentifier("assessment.protocol")
            }

            if !kind.citationIds.isEmpty {
                Section("Evidence") {
                    CoachSourcesLink(citationIds: kind.citationIds,
                                     identifier: "assessment.science")
                }
            }

            if summaries.isEmpty {
                Section {
                    ContentUnavailableView(
                        "No results yet",
                        systemImage: kind.symbol,
                        description: Text("Record your first test to start a trend the coach can track."))
                        .accessibilityIdentifier("assessment.empty")
                }
            } else {
                ForEach(summaries) { summary in
                    series(summary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle(kind.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                CadenceToolbarIconButton(
                    systemImage: "plus",
                    label: "Record result",
                    accessibilityIdentifier: "assessment.record") {
                        recording = true
                    }
            }
        }
        .sheet(isPresented: $recording) {
            RecordAssessmentView(kind: kind)
        }
    }

    // MARK: Per-series section

    @ViewBuilder
    private func series(_ summary: AssessmentSummary) -> some View {
        let history = results(for: summary)
        Section(AssessmentDisplay.seriesTitle(summary)) {
            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
                        latestBlock(summary)
                        Spacer(minLength: 8)
                        if summary.count >= 2 { TrendBadge(trend: summary.trend) }
                    }
                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        latestBlock(summary)
                        if summary.count >= 2 { TrendBadge(trend: summary.trend) }
                    }
                }

                if history.count >= 2 {
                    chart(history)
                        .frame(height: 160)
                        .accessibilityIdentifier("assessment.chart.\(summary.id)")
                }
                if let latest = history.last {
                    Text(latest.date, format: .dateTime.month().day().year())
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(history.reversed()) { row in
                HStack(spacing: CadenceTheme.rowGap) {
                    Text(row.date, format: .dateTime.month().day().year())
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Spacer(minLength: 8)
                    Text(AssessmentDisplay.value(row.value, kind: kind, unit: settings.unit))
                        .cadenceFont(.bodyMedium)
                        .monospacedDigit()
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                .frame(minHeight: CadenceTheme.hitTarget)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func latestBlock(_ summary: AssessmentSummary) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
            Text(AssessmentDisplay.value(summary.latest, kind: kind, unit: settings.unit))
                .cadenceFont(.title)
                .monospacedDigit()
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Latest · best \(AssessmentDisplay.value(summary.best, kind: kind, unit: settings.unit))")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func chart(_ history: [Assessment]) -> some View {
        Chart(history) { row in
            LineMark(x: .value("Date", row.date),
                     y: .value(kind.unit.rawValue, displayValue(row.value)))
                .foregroundStyle(CadenceTheme.accent)
            PointMark(x: .value("Date", row.date),
                      y: .value(kind.unit.rawValue, displayValue(row.value)))
                .foregroundStyle(CadenceTheme.accent)
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Assessment trend over time")
        .accessibilityValue(chartAXSummary(history))
    }

    /// Spoken summary of the trend for VoiceOver (the chart itself is opaque).
    private func chartAXSummary(_ history: [Assessment]) -> String {
        let sorted = history.sorted { $0.date < $1.date }
        guard let earliest = sorted.first, let latest = sorted.last else { return String(localized: "No readings yet") }
        let first = AssessmentDisplay.value(earliest.value, kind: kind, unit: settings.unit)
        let last = AssessmentDisplay.value(latest.value, kind: kind, unit: settings.unit)
        if sorted.count == 1 { return String(localized: "One reading, \(last)") }
        return String(localized: "\(sorted.count) readings, earliest \(first), latest \(last)")
    }

    /// Chart values follow the same display unit as the text: kg-tests convert to
    /// the user's preference; reps/seconds are unit-free.
    private func displayValue(_ value: Double) -> Double {
        kind.unit == .weightKg ? WorkoutMath.display(value, in: settings.unit) : value
    }
}
