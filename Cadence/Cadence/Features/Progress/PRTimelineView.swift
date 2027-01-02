import SwiftUI
import CoreTransferable
import SwiftData
import Charts
import UniformTypeIdentifiers
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Prepared PR-timeline values built off-main once per events/unit change.
private struct PRTimelinePrepared: Sendable {
    var rows: [PRTimelinePresenter.Row] = []
    var exerciseNames: [String] = []
    var rowsByExercise: [String: [PRTimelinePresenter.Row]] = [:]
    var eventsByExercise: [String: [PREvent]] = [:]

    static let empty = PRTimelinePrepared()

    static func make(events: [PREvent],
                     unit: MeasurementUnitPreference) -> PRTimelinePrepared {
        let rows = PRTimelinePresenter.rows(events: events, unit: unit)
        var names = Set<String>()
        var rowsByExercise: [String: [PRTimelinePresenter.Row]] = [:]
        var eventsByExercise: [String: [PREvent]] = [:]
        for event in events {
            names.insert(event.exerciseName)
            eventsByExercise[event.exerciseName, default: []].append(event)
        }
        for row in rows {
            rowsByExercise[row.exerciseName, default: []].append(row)
        }
        return PRTimelinePrepared(
            rows: rows,
            exerciseNames: names.sorted {
                $0.localizedStandardCompare($1) == .orderedAscending
            },
            rowsByExercise: rowsByExercise,
            eventsByExercise: eventsByExercise)
    }
}

private struct PRTimelineInputKey: Equatable {
    let count: Int
    let firstID: UUID?
    let lastID: UUID?
    let unit: MeasurementUnitPreference

    init(events: [PREvent], unit: MeasurementUnitPreference) {
        self.count = events.count
        self.firstID = events.first?.id
        self.lastID = events.last?.id
        self.unit = unit
    }
}

/// Lazy, on-demand PR share payload: PNG rasterization happens only when the
/// owner completes a ShareLink action, never while a row renders or scrolls.
struct PRSharePayload: Transferable {
    let event: PREvent
    let unit: MeasurementUnitPreference

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { payload in
            await MainActor.run {
                ShareCardRenderer.pngData(event: payload.event, unit: payload.unit) ?? Data()
            }
        }
    }
}

/// The Progress tab's personal-record timeline (FR-5.2, revenue plan Phase 6).
/// Renders the all-time PR progression per lift plus a "trophy shelf" of the most
/// recent records — each shareable as a branded PNG through `ShareCardRenderer`.
struct PRTimelineView: View {
    @Environment(AppSettings.self) private var settings
    let events: [PREvent]
    @State private var selectedExerciseName: String?
    @State private var prepared = PRTimelinePrepared.empty
    @State private var hasPrepared = false

    private var inputKey: PRTimelineInputKey {
        PRTimelineInputKey(events: events, unit: settings.unit)
    }

    private var selectedName: String? {
        guard !prepared.exerciseNames.isEmpty else { return nil }
        if let selectedExerciseName, prepared.exerciseNames.contains(selectedExerciseName) {
            return selectedExerciseName
        }
        return prepared.exerciseNames.first
    }

    private var selectedEvents: [PREvent] {
        guard let selectedName else { return [] }
        return prepared.eventsByExercise[selectedName] ?? []
    }

    private var selectedRows: [PRTimelinePresenter.Row] {
        guard let selectedName else { return [] }
        return prepared.rowsByExercise[selectedName] ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Personal records")
                .cadenceFont(.bodySemibold)
            Text("all-time bests \u{00b7} \(settings.prRule.displayName.lowercased())")
                .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary).padding(.bottom, 10)

            if !hasPrepared && !events.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 80)
                    .accessibilityLabel("Preparing personal records")
            } else if prepared.rows.isEmpty {
                Text("Log working sets and every time you beat an all-time best it lands here \u{2014} ready to share.")
                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                exercisePicker
                chart
                Divider().padding(.vertical, 10)
                VStack(spacing: 0) {
                    ForEach(Array(selectedRows.prefix(8).enumerated()), id: \.element.id) { idx, row in
                        if idx > 0 { Divider() }
                        prRow(row, event: selectedEvents.first { $0.id == row.id })
                    }
                }
            }
            Divider().padding(.top, 12).padding(.bottom, 8)
            CitationLink(citation: CitationRegistry.oneRMEstimation,
                         context: String(localized: "How PRs & estimated 1RM are computed"), compact: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityIdentifier("progress.prTimeline")
        .task(id: inputKey) {
            let events = events
            let unit = settings.unit
            let next = await Task.detached(priority: .userInitiated) {
                PRTimelinePrepared.make(events: events, unit: unit)
            }.value
            guard !Task.isCancelled else { return }
            prepared = next
            hasPrepared = true
            if let selectedExerciseName, !next.exerciseNames.contains(selectedExerciseName) {
                self.selectedExerciseName = nil
            }
        }
    }

    private var exercisePicker: some View {
        Picker("Exercise personal record", selection: Binding(
            get: { selectedName ?? "" },
            set: { selectedExerciseName = $0 })) {
            ForEach(prepared.exerciseNames, id: \.self) { name in
                Text(name).tag(name)
            }
        }
        .pickerStyle(.menu)
        .accessibilityIdentifier("progress.personalRecords.exercisePicker")
        .accessibilityLabel("Choose exercise personal record")
    }

    @ViewBuilder private var chart: some View {
        let series = selectedEvents.map { (name: $0.exerciseName, date: $0.date,
                                   value: WorkoutMath.display($0.value, in: settings.unit)) }
        Chart {
            ForEach(Array(series.enumerated()), id: \.offset) { _, p in
                LineMark(x: .value("Date", p.date), y: .value("PR", p.value))
                    .interpolationMethod(.stepEnd)
                PointMark(x: .value("Date", p.date), y: .value("PR", p.value))
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartPlotStyle { $0.frame(height: 160) }
        .accessibilityElement()
        .accessibilityLabel("\(selectedName ?? "Exercise") personal-record progression")
        .accessibilityValue("\(selectedEvents.count) records")
    }

    @ViewBuilder private func prRow(_ row: PRTimelinePresenter.Row, event: PREvent?) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(row.exerciseName.localizedExerciseName).cadenceFont(.body)
                Text(row.deltaLabel ?? "first-ever record")
                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 1) {
                Text(row.valueLabel).cadenceFont(.bodySemibold).monospacedDigit()
                Text(row.dateLabel).cadenceFont(.caption).foregroundStyle(CadenceTheme.textTertiary)
            }
            if let event {
                ShareLink(item: PRSharePayload(event: event, unit: settings.unit),
                          preview: SharePreview("\(row.exerciseName) PR")) {
                    Image(systemName: "square.and.arrow.up").cadenceFont(.body)
                }
                .accessibilityLabel("Share \(row.exerciseName) personal record")
            }
        }
        .padding(.vertical, 7)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(row.exerciseName), \(row.valueLabel), \(row.deltaLabel ?? "first-ever record")")
    }
}
