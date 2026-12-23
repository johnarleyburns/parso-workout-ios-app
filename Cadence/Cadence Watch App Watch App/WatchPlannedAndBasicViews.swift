import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 076 — ordered plan before opening the start flow.
struct WatchPlannedWorkoutDetailView: View {
    let row: WatchMyWorkoutRow
    var onStart: ((WatchSync.TodayPlan.Session) -> Void)? = nil
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var muscleLines: [String: String] = [:]

    private var session: WatchSync.TodayPlan.Session? {
        guard case .planned(let id) = row.source else { return nil }
        return watchManager.todayPlan?.sessions.first { $0.id == id }
    }

    var body: some View {
        WatchSummaryScrollView {
            VStack(alignment: .leading, spacing: 6) {
                WatchTitleSubtitleCard(
                    title: row.title,
                    subtitle: row.date.map { $0.formatted(.dateTime.month(.abbreviated).day()) }
                        ?? String(localized: "Today"))
                let prescriptions = session?.planPayload?.strength?.prescriptions ?? []
                if prescriptions.isEmpty {
                    ForEach(row.exerciseNames, id: \.self) { name in
                        exerciseRow(name: name, sets: [])
                    }
                } else {
                    ForEach(Array(prescriptions.enumerated()), id: \.offset) { _, prescription in
                        exerciseRow(name: prescription.exerciseName, sets: prescription.sets)
                    }
                }
                if onStart != nil, watchManager.isActive {
                    Text("Finish your current workout first.")
                        .watchCaption()
                        .foregroundStyle(WatchTone.attention)
                        .fixedSize(horizontal: false, vertical: true)
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watch.plannedDetail.dismiss")
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let session, let onStart {
                Button {
                    WatchHaptics.tap()
                    onStart(session)
                } label: {
                    Text("Review lift")
                        .watchBodyBold()
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .disabled(watchManager.isActive)
                .accessibilityIdentifier("watch.plannedDetail.start")
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(WatchTone.canvas)
            }
        }
        .watchScreenTitle("Planned")
        .accessibilityIdentifier("watch.plannedDetail")
        .task(id: row.id) { loadMuscles() }
    }

    @ViewBuilder
    private func exerciseRow(name: String, sets: [PlannedSetPrescription]) -> some View {
        WatchTitleSubtitleCard(
            title: name.localizedExerciseName,
            subtitle: exerciseSubtitle(name: name, sets: sets))
    }

    private func exerciseSubtitle(name: String, sets: [PlannedSetPrescription]) -> String {
        if let line = muscleLines[name], !line.isEmpty { return line }
        guard !sets.isEmpty else { return "" }
        let reps = sets.map { "\($0.targetReps)" }.joined(separator: " · ")
        return "\(sets.count) sets · \(reps)"
    }

    private func loadMuscles() {
        var next: [String: String] = [:]
        for name in row.exerciseNames {
            var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.name == name })
            descriptor.fetchLimit = 1
            guard let exercise = (try? context.fetch(descriptor))?.first else { continue }
            var parts: [String] = []
            let primary = WatchExerciseMuscleText.primary(for: exercise)
            if !primary.isEmpty { parts.append(primary) }
            parts.append(contentsOf: WatchExerciseMuscleText.supporting(for: exercise).prefix(1))
            if !parts.isEmpty { next[name] = parts.joined(separator: " · ") }
        }
        muscleLines = next
    }
}

/// Cladiron Watch v4 screen 084 — honest compact fallback for imported/legacy
/// records without a rich snapshot. No charts when samples are absent.
struct WatchBasicWorkoutFallbackView: View {
    let row: WatchMyWorkoutRow
    @Environment(AppSettings.self) private var watchSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        WatchSummaryScrollView {
            VStack(spacing: 6) {
                WatchTitleSubtitleCard(title: row.title, subtitle: dateText)
                if let metric = metricCard {
                    WatchTitleSubtitleCard(title: metric.0, subtitle: metric.1)
                }
                WatchTitleSubtitleCard(title: originName, subtitle: originSubtitle)
                Text("Heart rate and detail were not saved for this workout.")
                    .watchCaption()
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watch.basicSummary.dismiss")
            }
        }
        .watchScreenTitle("Imported")
        .accessibilityIdentifier("watch.basicSummary")
    }

    private var dateText: String {
        row.date?.formatted(.dateTime.month(.abbreviated).day()) ?? ""
    }

    private var metricCard: (String, String)? {
        if row.showsSetCount {
            return (String(localized: "\(row.setCount) \(String(localized: "sets"))"), "")
        }
        var titleParts: [String] = []
        var subtitle = ""
        if let seconds = row.durationSeconds, seconds >= 60 {
            titleParts.append("\(Int((seconds / 60).rounded())) min")
        }
        if let meters = row.distanceMeters, meters > 0 {
            let unit = watchSettings.distanceUnit
            let value = unit == .miles ? meters / 1609.344 : meters / 1000
            subtitle = String(format: "%.1f %@", value, unit.abbreviation)
        }
        guard !titleParts.isEmpty || !subtitle.isEmpty else { return nil }
        return (titleParts.joined(separator: " "), subtitle)
    }

    private var originName: String {
        guard let origin = row.originLabel else { return String(localized: "Watch") }
        return origin.replacingOccurrences(of: "Imported from ", with: "")
    }

    private var originSubtitle: String {
        row.originLabel == nil ? String(localized: "Recorded workout") : String(localized: "Imported workout")
    }
}
