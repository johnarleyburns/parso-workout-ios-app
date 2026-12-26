import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension WorkoutSummaryView {
    // MARK: Strength exercises

    /// Every exercise expands **in place** to a read-only, per-performer set list
    /// (field test 2026-08-18 #1, decisions **D6**/**D7**): the old bottom
    /// `Partners` roll-up is gone because those numbers now live in these rows.
    /// The full exercise list is shown by default; per-exercise rows still
    /// expand in place for set detail.
    var strengthSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Exercises").cadenceFont(.bodySemibold)
            ForEach(data.exercises, id: \.name) { ex in
                let key = ex.sourceExerciseID?.uuidString ?? ex.name
                WorkoutSummaryExerciseRow(
                    line: ex,
                    unit: settings.unit,
                    isExpanded: expandedExerciseIDs.contains(key),
                    idPrefix: "summary.exercise",
                    onToggle: {
                        withAnimation {
                            if expandedExerciseIDs.contains(key) {
                                expandedExerciseIDs.remove(key)
                            } else {
                                expandedExerciseIDs.insert(key)
                            }
                        }
                    })
            }
            Text("Tap an exercise to see every set. Use Edit to change them.")
                .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("summary.exercises")
    }

    var summaryMetrics: [(title: String, value: String, id: String)] {
        var items: [(String, String, String)] = [
            (String(localized: "Duration"), Format.duration(data.durationSec), "summary.duration")
        ]
        if data.kind == .strength {
            // The volume and rep totals were removed from the summary;
            // Sets now occupies that first metric slot.
            items.append((String(localized: "Sets"), Format.integer(data.setCount), "summary.metric.sets"))
        } else {
            // Swimming (round4b feedback #3): laps, not distance/pace.
            if let laps = data.laps {
                let value = data.targetLaps.map { "\(laps)/\($0)" } ?? "\(laps)"
                items.append((String(localized: "Laps"), value, "summary.metric.laps"))
            } else if let d = data.distanceM {
                items.append((String(localized: "Distance"), Format.distance(d), "summary.metric.distance"))
                items.append((String(localized: "Pace"), CardioMath.formatPace(secPerKm: data.paceSecPerKm),
                              "summary.metric.pace"))
            }
            if let elevation = data.elevation {
                items.append((String(localized: "Elevation"), elevation.text(unit: DistanceFormat.storedUnit()),
                              "summary.metric.elevation"))
            }
            if let avg = data.avgHR {
                items.append((String(localized: "Avg HR"), Format.heartRate(avg), "summary.metric.avgHR"))
            }
            if let mx = data.maxHR {
                items.append((String(localized: "Max HR"), Format.heartRate(mx), "summary.metric.maxHR"))
            }
        }
        return items
    }

}
