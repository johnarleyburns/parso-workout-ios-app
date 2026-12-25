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
            Text("Extra challenge")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
            Spacer(minLength: 0)
            ProgressView()
                .controlSize(.regular)
        }
        .homeSecondaryReservedHeight()
        .padding(.vertical, CadenceTheme.rowVerticalPadding)
        .padding(.horizontal, CadenceTheme.cardInset)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Extra challenge"))
        .accessibilityValue(Text("Loading..."))
        .accessibilityIdentifier("home.recommendAnotherWorkout.loading")
    }
}

struct HomeRecommendAnotherWorkoutCard: View {
    let recommendation: HomeRecommendation
    let onStart: () -> Void
    let onShowAnother: () -> Void
    /// Opens the workout itself, with no summary page in between.
    var onPreview: (() -> Void)?

    @Environment(AppSettings.self) private var settings
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showInfo = false

    var body: some View {
        Button {
            if let onPreview { onPreview() } else { showInfo = true }
        } label: {
            HStack(spacing: CadenceTheme.rowGap) {
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text("Extra challenge")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                    Text(recommendation.title)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .homeTitleLines(1, dynamicTypeSize)
                        .accessibilityIdentifier("home.recommendAnotherWorkout.title")
                    Text(timeText)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityIdentifier("home.recommendAnotherWorkout.time")
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: recommendation.symbol)
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minWidth: CadenceTheme.hitTarget, minHeight: CadenceTheme.hitTarget)
                    .accessibilityHidden(true)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .homeSecondaryReservedHeight()
            .padding(.vertical, CadenceTheme.rowVerticalPadding)
            // Lines up with the text inside the card above.
            .padding(.horizontal, CadenceTheme.cardInset)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: [String(localized: "Extra challenge"), recommendation.title, timeText]
            .filter { !$0.isEmpty }.joined(separator: ", ")))
        .accessibilityHint(Text("Opens the recommendation details"))
        .accessibilityIdentifier("home.recommendAnotherWorkout")
        .contextMenu {
            if onPreview != nil {
                Button("Another", systemImage: "arrow.triangle.2.circlepath", action: onShowAnother)
            }
        }
        .sheet(isPresented: $showInfo) {
            HomeRecommendationDetailSheet(
                recommendation: recommendation,
                timeText: timeText,
                titleText: String(localized: "Extra challenge"),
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
