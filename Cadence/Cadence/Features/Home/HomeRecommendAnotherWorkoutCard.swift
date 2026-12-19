import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Secondary recommendation shown below Your Schedule Today. The engine has
/// already accounted for the day's scheduled activities and prefers a
/// different modality, so this is a secondary row that opens the existing
/// recommendation detail instead of competing with the primary hero's Start.
struct HomeRecommendAnotherWorkoutLoadingCard: View {
    var body: some View {
        HStack(spacing: CadenceTheme.rowGap) {
            Image(systemName: "sparkles")
                .foregroundStyle(CadenceTheme.accentText)
                .frame(width: CadenceTheme.rowIconColumn)
                .accessibilityHidden(true)
            Text("Recommend another workout")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
            Spacer(minLength: 0)
            ProgressView()
                .controlSize(.regular)
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Recommend another workout"))
        .accessibilityValue(Text("Loading..."))
        .accessibilityIdentifier("home.recommendAnotherWorkout.loading")
    }
}

struct HomeRecommendAnotherWorkoutCard: View {
    let recommendation: HomeRecommendation
    let onStart: () -> Void
    let onShowAnother: () -> Void

    @Environment(AppSettings.self) private var settings
    @State private var showInfo = false

    var body: some View {
        Button {
            showInfo = true
        } label: {
            HStack(spacing: CadenceTheme.rowGap) {
                Image(systemName: recommendation.symbol)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(width: CadenceTheme.rowIconColumn)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text("Recommend another workout")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                    Text(recommendation.title)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("home.recommendAnotherWorkout.title")
                    Text(timeText)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityIdentifier("home.recommendAnotherWorkout.time")
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, CadenceTheme.rowVerticalPadding)
            .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Recommend another workout, \(recommendation.title), \(timeText)"))
        .accessibilityHint(Text("Opens the recommendation details"))
        .accessibilityIdentifier("home.recommendAnotherWorkout")
        .sheet(isPresented: $showInfo) {
            HomeRecommendationDetailSheet(
                recommendation: recommendation,
                timeText: timeText,
                titleText: String(localized: "Recommend another workout"),
                onStart: onStart,
                onShowAnother: onShowAnother)
        }
    }

    private var timeText: String {
        switch recommendation.choice {
        case .strength(let routine):
            let editable = EditablePlan.from(
                plan: routine.plan, ladder: nil, unit: settings.unit,
                warmupMinutes: settings.warmupMinutes,
                cooldownMinutes: settings.cooldownMinutes)
            let minutes = WorkoutDurationEstimator.estimate(
                plan: editable, workSecondsSamples: [])?.minutes ?? 30
            return String(localized: "\(minutes) min")
                + " · " + String(localized: "\(routine.exerciseCount) exercises")
        case .cardio:
            return String(localized: "\(recommendation.durationMinutes ?? 30) min")
        case .yoga(let flowName, let minutes, let poses):
            return "\(flowName) · \(String(localized: "\(minutes) min")) · \(String(localized: "\(poses) poses"))"
        case .goalAchieved, .browse:
            return ""
        }
    }
}
