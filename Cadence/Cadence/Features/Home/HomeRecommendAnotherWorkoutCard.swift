import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

private enum HomeRecommendAnotherCardMetrics {
    static let titleLineLimit = 1
}

/// Secondary recommendation shown below Your Schedule Today. The engine has
/// already accounted for the day's scheduled activities and prefers a
/// different modality, so this card is optional and visually lighter than the
/// primary scheduled workout card.
struct HomeRecommendAnotherWorkoutLoadingCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Recommend another workout", systemImage: "sparkles")
                .font(CadenceType.captionSemibold)
                .foregroundStyle(CadenceTheme.accentText)
            Spacer(minLength: 0)
            HStack {
                Spacer(minLength: 0)
                ProgressView()
                    .controlSize(.regular)
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
        }
        .padding(LayoutMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: CGFloat(LayoutMetrics.recommendedCardHeight), alignment: .topLeading)
        .cadenceGlassCard(in: CadenceCardShape.rounded, tint: .blue)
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
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Label("Recommend another workout", systemImage: "sparkles")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                Spacer(minLength: 0)
                Button {
                    showInfo = true
                } label: {
                    Image(systemName: "info.circle")
                        .font(CadenceType.bodySemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Info"))
                .accessibilityIdentifier("home.recommendAnotherWorkout.info")
            }

            HStack(alignment: .top, spacing: 12) {
                Image(systemName: recommendation.symbol)
                    .font(CadenceType.title)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minWidth: 38, minHeight: 38)
                    .background(CadenceTheme.accent.opacity(0.14), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(recommendation.title)
                        .font(CadenceType.bodySemibold)
                        .lineLimit(HomeRecommendAnotherCardMetrics.titleLineLimit)
                        .accessibilityIdentifier("home.recommendAnotherWorkout.title")
                    Label(timeText, systemImage: "clock")
                        .font(CadenceType.caption)
                        .foregroundStyle(CadenceTheme.accentText)
                        .accessibilityIdentifier("home.recommendAnotherWorkout.time")
                    Text(recommendation.reason)
                        .font(CadenceType.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .truncationMode(.tail)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                        .accessibilityIdentifier("home.recommendAnotherWorkout.reason")
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 10) {
                Button(action: onStart) {
                    Label("Start", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .font(CadenceType.bodySemibold)
                .buttonStyle(.bordered)
                .tint(CadenceTheme.accent)
                .accessibilityIdentifier("home.recommendAnotherWorkout.start")

                Button(action: onShowAnother) {
                    Label("Another", systemImage: "arrow.triangle.2.circlepath")
                }
                .font(CadenceType.captionSemibold)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityIdentifier("home.recommendAnotherWorkout.another")
            }
        }
        .padding(LayoutMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: CGFloat(LayoutMetrics.recommendedCardHeight), alignment: .topLeading)
        .cadenceGlassCard(in: CadenceCardShape.rounded, tint: .blue)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.recommendAnotherWorkout")
        .sheet(isPresented: $showInfo) {
            HomeRecommendationDetailSheet(
                recommendation: recommendation,
                timeText: timeText,
                titleText: String(localized: "Recommend another workout"))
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
