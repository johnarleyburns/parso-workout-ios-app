import SwiftUI
import CadenceCore
import CadencePhoneFeatures

/// The one-tap recommendation card between Coach says and Start a Workout.
/// It never starts a workout automatically: Start opens the existing strength
/// review or cardio setup flow, and Another reruns the novelty-aware engine.
struct HomeRecommendedForYouCard: View {
    let recommendation: HomeRecommendation
    let onStart: () -> Void
    let onShowAnother: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Recommended for You", systemImage: "sparkles")
                .font(CadenceType.captionSemibold)
                .foregroundStyle(CadenceTheme.accentText)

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
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("home.recommendedForYou.title")
                    if let detail = detailText {
                        Text(detail)
                            .font(CadenceType.caption)
                            .foregroundStyle(CadenceTheme.accentText)
                    }
                    if case .strength(let routine) = recommendation.choice,
                       !routine.exerciseSummary.isEmpty {
                        Text(routine.exerciseSummary)
                            .font(CadenceType.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("home.recommendedForYou.exercises")
                    }
                    Text(recommendation.reason)
                        .font(CadenceType.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let note = recommendation.contextNote, !note.isEmpty {
                        Label(note, systemImage: recommendation.isOutdoor ? "location.fill" : "house.fill")
                            .font(CadenceType.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            HStack(spacing: 10) {
                Button(action: onStart) {
                    Label("Start", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .font(CadenceType.bodySemibold)
                .cadenceGlassButton(prominent: true, tint: CadenceTheme.accent)
                .accessibilityIdentifier("home.recommendedForYou.start")

                Button(action: onShowAnother) {
                    Label("Another", systemImage: "arrow.triangle.2.circlepath")
                }
                .font(CadenceType.bodySemibold)
                .buttonStyle(.bordered)
                .accessibilityIdentifier("home.recommendedForYou.another")
            }
        }
        .padding(LayoutMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceGlassCard(in: CadenceCardShape.rounded, tint: .green)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.recommendedForYou")
    }

    private var detailText: String? {
        switch recommendation.choice {
        case .strength(let routine):
            return "\(routine.exerciseCount) exercises · \(routine.plannedSetTotal) sets"
        case .cardio:
            return recommendation.durationMinutes.map { "\($0) min" }
        }
    }
}
