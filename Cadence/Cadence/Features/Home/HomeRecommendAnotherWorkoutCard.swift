import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Secondary recommendation shown below Your Schedule Today. The engine has
/// already accounted for the day's scheduled activities and prefers a
/// different modality, so this card is lighter than the primary scheduled hero.
struct HomeRecommendAnotherWorkoutLoadingCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Label("Recommend another workout", systemImage: "sparkles")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.accentText)
            HStack {
                Spacer(minLength: 0)
                ProgressView()
                    .controlSize(.regular)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 88)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: CGFloat(LayoutMetrics.recommendedCardHeight), alignment: .topLeading)
        .cadenceCard()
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
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack(alignment: .center, spacing: 8) {
                Label("Recommend another workout", systemImage: "sparkles")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                Spacer(minLength: 0)
                Button {
                    showInfo = true
                } label: {
                    Image(systemName: "info.circle")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                        .frame(minWidth: CadenceTheme.hitTarget,
                               minHeight: CadenceTheme.hitTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Info"))
                .accessibilityIdentifier("home.recommendAnotherWorkout.info")
            }

            HStack(alignment: .top, spacing: CadenceTheme.cardSpacing) {
                Image(systemName: recommendation.symbol)
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minWidth: CadenceTheme.hitTarget, minHeight: CadenceTheme.hitTarget)
                    .background(CadenceTheme.accent.opacity(0.14), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text(recommendation.title)
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("home.recommendAnotherWorkout.title")
                    Label(timeText, systemImage: "clock")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.accentText)
                        .accessibilityIdentifier("home.recommendAnotherWorkout.time")
                    Text(recommendation.reason)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .lineLimit(2)
                        .truncationMode(.tail)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                        .accessibilityIdentifier("home.recommendAnotherWorkout.reason")
                }
            }

            HStack(spacing: 10) {
                Button(action: onStart) {
                    Label("Start", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .accessibilityIdentifier("home.recommendAnotherWorkout.start")

                Button(action: onShowAnother) {
                    Label("Another", systemImage: "arrow.triangle.2.circlepath")
                }
                .buttonStyle(.plain)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(minHeight: CadenceTheme.hitTarget)
                .accessibilityIdentifier("home.recommendAnotherWorkout.another")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: CGFloat(LayoutMetrics.recommendedCardHeight), alignment: .topLeading)
        .cadenceCard()
        .accessibilityElement(children: .contain)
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
        }
    }
}
