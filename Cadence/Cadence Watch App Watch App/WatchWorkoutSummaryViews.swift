import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Bound summary content to the visible Watch width before laying out charts
/// and text. Long labels must grow vertically, never widen the scroll content.
struct WatchSummaryScrollView<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .containerRelativeFrame(.horizontal, alignment: .leading)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
    }
}

/// Keep compact metrics on one row when they fit; long translations and larger
/// text sizes put the value below its label instead of clipping either edge.
struct WatchSummaryMetricRow: View {
    let label: String
    let value: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                caption.fixedSize()
                Spacer(minLength: 0)
                metric.fixedSize()
            }
            VStack(alignment: .leading, spacing: 2) {
                caption.fixedSize(horizontal: false, vertical: true)
                metric.fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(value))
    }

    private var caption: some View {
        Text(label).font(WatchType.caption).foregroundStyle(.secondary)
    }

    private var metric: some View {
        Text(value).font(WatchType.captionBold.monospaced()).monospacedDigit()
    }
}

/// Shared static HR content (chart, avg/max, credit rows, coverage) for completion and history.
struct WatchSummaryHeartRateBlock: View {
    let presentation: WatchWorkoutSummaryPresentation
    let profile: CardioIntensityProfile
    var storedSummary: CardioMinuteSummary?
    var pending = false

    var body: some View {
        if presentation.showsHeartRateChart {
            VStack(alignment: .leading, spacing: 4) {
                WatchHeartRateSection(hrSamples: presentation.hrSamples, intensityProfile: profile,
                                      sessionDuration: presentation.durationSeconds, storedSummary: storedSummary)
                if let coverage = presentation.coverage {
                    let shown = pending
                        ? WatchStrengthHRCoverage.presentation(
                            summary: storedSummary, sampleCount: presentation.hrSamples.count, pending: true)
                        : coverage
                    // Silence on success: only say something when there's a
                    // problem (partial/missing coverage) worth acting on.
                    if shown.kind != .complete {
                        Text(shown.text).font(WatchType.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityLabel(shown.accessibilityLabel)
                            .accessibilityIdentifier("watchSummary.hrCoverage")
                    }
                }
            }
        }
    }
}

/// Read-only summary of a completed workout from history. No receipts or completion actions.
struct WatchHistoricalWorkoutSummaryView: View {
    let summary: WatchWorkoutHistorySummary
    @Environment(AppSettings.self) private var watchSettings

    private var presentation: WatchWorkoutSummaryPresentation {
        WatchWorkoutSummaryPresentation.make(summary: summary, unit: watchSettings.unit, isHistorical: true)
    }

    var body: some View {
        let p = presentation
        WatchSummaryScrollView {
            VStack(alignment: .leading, spacing: 6) {
                (Text(p.start, format: .dateTime.month().day()) + Text(verbatim: " · \(Self.format(p.durationSeconds))"))
                    .font(WatchType.bodySemibold)
                    .fixedSize(horizontal: false, vertical: true)
                if p.kind == .strength {
                    if let sets = p.workingSetCount {
                        (Text("\(sets) sets") + Text(verbatim: p.volumeText.map { " · \($0)" } ?? ""))
                            .font(WatchType.caption).foregroundStyle(WatchTone.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    if let meters = p.distanceMeters, meters > 0 {
                        let unit = watchSettings.distanceUnit
                        let value = unit == .miles ? meters / 1609.344 : meters / 1000
                        Text(verbatim: String(format: "%.2f %@", value, unit.abbreviation))
                            .font(WatchType.caption).foregroundStyle(WatchTone.secondary)
                    }
                    if let laps = p.laps {
                        Text("Laps \(laps)").font(WatchType.caption).foregroundStyle(WatchTone.secondary)
                    }
                }
                WatchSummaryHeartRateBlock(presentation: p, profile: watchSettings.resolvedCardioIntensityProfile,
                                           storedSummary: summary.minuteSummary)
                if p.omissions.contains(.heartRate) {
                    Text("No heart rate was recorded for this workout.")
                        .font(WatchType.caption).foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if p.kind == .strength {
                    ForEach(Array(p.exercises.enumerated()), id: \.offset) { _, exercise in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exercise.name.localizedExerciseName).font(WatchType.bodySemibold)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(exercise.setTexts.joined(separator: " · ")).font(WatchType.caption).foregroundStyle(WatchTone.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        .navigationTitle(p.title)
        .accessibilityIdentifier("watch.historySummary")
    }

    private static func format(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        return total >= 3600
            ? String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
            : String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// Resolves a My Workouts row to its detail, loading the stored data it needs.
struct WatchMyWorkoutDestination: View {
    let row: WatchMyWorkoutRow
    let pendingCardioCompletions: [WatchCardioCompletion]
    var onStartPlanned: ((WatchSync.TodayPlan.Session) -> Void)? = nil
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var watchSettings
    @State private var summary: WatchWorkoutHistorySummary?
    @State private var loaded = false

    private var route: WatchMyWorkoutRoute { WatchMyWorkoutRoute.route(for: row) }

    var body: some View {
        Group {
            switch route {
            case .plannedDetail:
                WatchPlannedWorkoutDetailView(row: row, onStart: onStartPlanned)
            case .strengthSummary, .cardioSummary:
                if let summary {
                    WatchHistoricalWorkoutSummaryView(summary: summary)
                } else if loaded {
                    WatchBasicWorkoutFallbackView(row: row)
                } else {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            case .cardioFallback:
                WatchBasicWorkoutFallbackView(row: row)
            }
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        // Never fetch a session, decode its HR, or build the summary inside
        // body: the push transition used to hitch on exactly that work.
        .task(id: row.id) { await load() }
    }

    private func load() async {
        guard !loaded else { return }
        let profile = watchSettings.resolvedCardioIntensityProfile
        let pending = pendingCardioCompletions
        let route = route
        let needsLoad: Bool
        switch route {
        case .strengthSummary, .cardioSummary: needsLoad = true
        default: needsLoad = false
        }
        guard needsLoad else {
            loaded = true
            return
        }
        let container = context.container
        let value: WatchWorkoutHistorySummary? = await Task.detached(priority: .userInitiated) {
            let bg = ModelContext(container)
            switch route {
            case .strengthSummary(let id):
                let descriptor = FetchDescriptor<WorkoutSession>(
                    predicate: #Predicate { $0.id == id })
                guard let session = (try? bg.fetch(descriptor))?.first else { return nil }
                return WatchWorkoutHistorySummary.make(session: session, profile: profile)
            case .cardioSummary(let id):
                let descriptor = FetchDescriptor<WatchCardioHistoryRecord>(
                    predicate: #Predicate { $0.id == id })
                if let data = (try? bg.fetch(descriptor))?.first?.summaryData,
                   let summary = WatchWorkoutHistorySummary.decode(data) { return summary }
                return pending.first { $0.id == id }.map {
                    .make(completion: $0, profile: profile)
                }
            default:
                return nil
            }
        }.value
        guard !Task.isCancelled else { return }
        summary = value
        loaded = true
    }
}

/// Lightweight planned-workout detail; never presented as a completed summary.
struct WatchPlannedWorkoutDetailView: View {
    let row: WatchMyWorkoutRow
    var onStart: ((WatchSync.TodayPlan.Session) -> Void)? = nil
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings

    private var session: WatchSync.TodayPlan.Session? {
        guard case .planned(let id) = row.source else { return nil }
        return watchManager.todayPlan?.sessions.first { $0.id == id }
    }

    var body: some View {
        WatchSummaryScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text("Planned")
                    .font(WatchType.bodySemibold)
                    .foregroundStyle(WatchTone.accent)
                if let date = row.date {
                    Text(date, format: .dateTime.month().day().year())
                        .font(WatchType.caption)
                        .foregroundStyle(WatchTone.secondary)
                }
                let prescriptions = session?.planPayload?.strength?.prescriptions ?? []
                if prescriptions.isEmpty {
                    ForEach(Array(row.exerciseNames.enumerated()), id: \.offset) { _, name in
                        exerciseRow(name: name, sets: [])
                    }
                } else {
                    ForEach(Array(prescriptions.enumerated()), id: \.offset) { _, prescription in
                        exerciseRow(name: prescription.exerciseName, sets: prescription.sets)
                    }
                }
                if let session, let onStart {
                    if watchManager.isActive {
                        Text("Finish your current workout first.")
                            .font(WatchType.caption)
                            .foregroundStyle(WatchTone.attention)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Button {
                        WatchHaptics.tap()
                        onStart(session)
                    } label: {
                        Label("Start", systemImage: "play.fill")
                    }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .disabled(watchManager.isActive)
                    .accessibilityIdentifier("watch.plannedDetail.start")
                }
            }
        }
        .navigationTitle(row.title)
        .accessibilityIdentifier("watch.plannedDetail")
    }

    @ViewBuilder
    private func exerciseRow(name: String, sets: [PlannedSetPrescription]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name.localizedExerciseName)
                .font(WatchType.body)
                .fixedSize(horizontal: false, vertical: true)
            if !sets.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(sets.count) sets")
                        .foregroundStyle(WatchTone.secondary)
                    let reps = sets.map { "\($0.targetReps)" }.joined(separator: " · ")
                    Text(verbatim: loadLine(reps: reps, sets: sets))
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(WatchType.caption)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }

    private func loadLine(reps: String, sets: [PlannedSetPrescription]) -> String {
        guard let weight = sets.compactMap(\.targetWeightKg).first else { return reps }
        return "\(reps) · \(Format.weight(weight, unit: watchSettings.unit))"
    }
}

/// Honest compact fallback for legacy rows with no rich snapshot: only the recorded basics.
struct WatchBasicWorkoutFallbackView: View {
    let row: WatchMyWorkoutRow
    @Environment(AppSettings.self) private var watchSettings
    var body: some View {
        WatchSummaryScrollView {
            VStack(alignment: .leading, spacing: 6) {
                if let date = row.date {
                    Text(date, format: .dateTime.month().day().year())
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if row.showsSetCount {
                    Text("\(row.setCount) sets").font(WatchType.bodySemibold)
                }
                if let summary = row.cardioSummary(distanceUnit: watchSettings.distanceUnit) {
                    Text(summary).font(WatchType.bodySemibold)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let origin = row.originLabel {
                    Text(origin).foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("Heart rate and detail were not saved for this workout.")
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(WatchType.caption)
        }
        .navigationTitle(row.title)
        .accessibilityIdentifier("watch.basicSummary")
    }
}
