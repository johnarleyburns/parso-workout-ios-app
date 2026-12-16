import SwiftUI
import Charts
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// A deliberately small exercise-level drill-down. The Progress tab remains
/// the overview; this view answers the common follow-up question without
/// making Home or Progress fetch another history projection.
struct ExerciseProgressView: View {
    let exercise: Exercise

    @Environment(AppSettings.self) private var settings

    private var points: [WorkoutRepository.TrendPoint] {
        WorkoutRepository.trendSeries(for: exercise,
                                      rule: settings.prRule,
                                      formula: settings.formula)
    }

    private var progressSummary: ExerciseProgressPresenter.Summary {
        ExerciseProgressPresenter.summary(points: points)
    }

    var body: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    summary
                    if points.count >= 2 {
                        Chart {
                            ForEach(points) { point in
                                LineMark(
                                    x: .value("Date", point.date),
                                    y: .value(settings.prRule.displayName, displayValue(point.value)))
                                    .interpolationMethod(.linear)
                                PointMark(
                                    x: .value("Date", point.date),
                                    y: .value(settings.prRule.displayName, displayValue(point.value)))
                            }
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 220)
                        .accessibilityElement()
                        .accessibilityLabel("\(exercise.name) \(settings.prRule.displayName) trend")
                        .accessibilityValue(accessibilitySummary)
                    } else {
                        ContentUnavailableView(
                            "Not enough history yet",
                            systemImage: "chart.line.uptrend.xyaxis",
                            description: Text("Log this exercise in at least two workouts to see a trend."))
                    }
                    Text("Working sets only · \(settings.prRule.displayName)")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .navigationTitle("Exercise Progress")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("exercise.progress")
    }

    private var summary: some View {
        HStack(spacing: 10) {
            metric(String(localized: "Latest"), value: progressSummary.latest.map {
                "\($0.date.formatted(date: .abbreviated, time: .omitted)) · \(displayText($0.value))"
            } ?? "—")
            metric(String(localized: "Best"), value: progressSummary.best.map(displayText) ?? "—")
            metric(String(localized: "Sessions"), value: String(progressSummary.sessionCount))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityIdentifier("exercise.progress.summary")
    }

    private func metric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).cadenceFont(.caption).foregroundStyle(.secondary)
            Text(value).cadenceFont(.bodySemibold).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func displayValue(_ value: Double) -> Double {
        WorkoutMath.display(value, in: settings.unit)
    }

    private func displayText(_ value: Double) -> String {
        Format.weight(value, unit: settings.unit, decimals: 1)
    }

    private var accessibilitySummary: String {
        guard let latest = progressSummary.latest else { return String(localized: "No logged history.") }
        return String(localized: "Latest \(displayText(latest.value)); best \(progressSummary.best.map(displayText) ?? "unknown"); \(progressSummary.sessionCount) training days.")
    }
}
