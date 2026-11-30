import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension CoachSaysContexts {
    /// Facts for the Progress tab's currently selected section. The model gets
    /// the same numbers the cards below it show, so the message can name the
    /// lift, streak, test, PR, intensity, effort, or readiness result.
    static func progress(question: ProgressQuestion,
                         sessions: [WorkoutSession],
                         assessments: [Assessment],
                         strengthData: StrengthProgressChartData?,
                         selectedLifts: Set<String>,
                         prEvents: [PREvent],
                         facts: TrainingFacts?,
                         readiness: ReadinessEntry?,
                         unit: MeasurementUnitPreference,
                         now: Date = Date()) -> CoachSaysContext {
        var lines = ["Progress section: \(question.displayName)."]
        switch question {
        case .strengthOverTime:
            let series = strengthData?.series ?? []
            let chosen = series.filter {
                selectedLifts.isEmpty || selectedLifts.contains($0.exercise)
            }
            let shown = chosen.isEmpty ? Array(series.prefix(3)) : Array(chosen.prefix(3))
            if shown.isEmpty {
                lines.append("No lift history has been charted yet.")
            } else {
                for lift in shown {
                    let delta = lift.current - lift.baseline
                    let direction = lift.trend == .rising ? "up"
                        : lift.trend == .declining ? "down" : "flat"
                    lines.append("\(lift.exercise): current e1RM \(Format.weight(lift.current, unit: unit)); \(direction) \(Format.weight(abs(delta), unit: unit)) from the first charted week.")
                }
            }
            if let latest = prEvents.last {
                lines.append("Latest PR: \(latest.exerciseName) \(Format.weight(latest.weightKg, unit: unit)) for \(latest.reps) reps on \(shortDate(latest.date)).")
            }

        case .consistency:
            let calendar = Calendar.current
            let end = calendar.date(byAdding: .day, value: 1,
                                    to: calendar.startOfDay(for: now)) ?? now
            let start = calendar.date(byAdding: .day, value: -7 * 17, to: end) ?? end
            let display = ConsistencyHeatmapPresenter.display(
                sessionDates: sessions.filter { $0.deletedAt == nil }.map(\.date),
                range: DateInterval(start: start, end: end),
                calendar: calendar)
            lines.append("Trained \(display.trainedDays) days in the heatmap window.")
            lines.append("Current streak: \(display.currentStreak) days; longest streak: \(display.longestStreak) days.")
            let recent = sessions.filter {
                $0.deletedAt == nil && $0.date >= (calendar.date(byAdding: .day, value: -28, to: now) ?? now)
            }.count
            lines.append("Sessions in the last 4 weeks: \(recent).")

        case .tests:
            let summaries = facts?.assessments ?? AssessmentMath.summaries(from: assessments)
            if summaries.isEmpty {
                lines.append("No tests have been logged yet.")
            } else {
                for summary in summaries.prefix(3) {
                    let name = summary.exerciseName.map { "\(summary.kind.displayName) — \($0)" }
                        ?? summary.kind.displayName
                    lines.append("\(name): latest \(assessmentValue(summary.latest, kind: summary.kind, unit: unit)); change \(assessmentValue(summary.delta, kind: summary.kind, unit: unit)) since baseline; \(summary.daysSinceLatest(now: now)) days since the last test.")
                }
            }
            if let due = facts?.assessmentsDueForRetest.first {
                lines.append("Test due for retest: \(due.kind.displayName).")
            }

        case .personalRecords:
            if prEvents.isEmpty {
                lines.append("No PR events have been recorded yet.")
            } else {
                let recent = prEvents.filter {
                    $0.date >= (Calendar.current.date(byAdding: .day, value: -30, to: now) ?? now)
                }
                lines.append("PR events in the last 30 days: \(recent.count).")
                for event in prEvents.suffix(3).reversed() {
                    lines.append("\(event.exerciseName) \(Format.weight(event.weightKg, unit: unit)) for \(event.reps) reps on \(shortDate(event.date)).")
                }
            }

        case .intensity:
            if let intensity = facts?.intensity, intensity.sampleCount > 0 {
                lines.append("Loaded working sets: \(intensity.sampleCount).")
                lines.append("Heavy: \(percent(intensity.heavy)); moderate: \(percent(intensity.moderate)); light: \(percent(intensity.light)).")
            } else {
                lines.append("No loaded working sets in the intensity window.")
            }

        case .effort:
            if let rpe = facts?.avgRPE {
                lines.append("Average RPE: \(String(format: "%.1f", rpe)); average reps in reserve: \(String(format: "%.1f", max(0, 10 - rpe))).")
            } else {
                lines.append("No RPE values have been logged in the effort window.")
            }
            if let total = facts?.totalWorkingSets {
                lines.append("Working sets in the last week: \(total).")
            }

        case .readiness:
            if let readiness {
                lines.append("Readiness today: energy \(readiness.fatigueEnergy)/5, soreness \(readiness.muscleSoreness)/5, sleep \(readiness.sleepQuality)/5, stress \(readiness.stressMood)/5.")
                if readiness.hasPainOrIllnessConcern {
                    lines.append("Pain or illness concern reported today.")
                }
            } else {
                lines.append("No readiness check-in has been logged today.")
            }

        case .workoutHistory, .observations:
            let active = sessions.filter { $0.deletedAt == nil }
            lines.append("Workouts in history: \(active.count).")
            if let last = active.max(by: { $0.date < $1.date }) {
                lines.append("Most recent workout: \(last.title.isEmpty ? "Workout" : last.title) on \(shortDate(last.date)).")
            }
        }
        return CoachSaysContext(surface: .progress, facts: lines, refreshKey: question.rawValue)
    }

    private static func assessmentValue(_ value: Double,
                                        kind: AssessmentKind,
                                        unit: MeasurementUnitPreference) -> String {
        switch kind.unit {
        case .weightKg:
            return Format.weight(value, unit: unit)
        case .reps:
            return "\(Int(value.rounded())) reps"
        case .seconds:
            return Format.duration(value)
        case .mlKgMin:
            return "\(String(format: "%.1f", value)) mL/kg/min"
        case .watts:
            return "\(Int(value.rounded())) W"
        }
    }

    private static func percent(_ fraction: Double) -> String {
        "\(Int((fraction * 100).rounded()))%"
    }

    private static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day())
    }
}
