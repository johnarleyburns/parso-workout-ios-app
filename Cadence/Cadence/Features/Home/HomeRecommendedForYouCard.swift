import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

private enum HomeRecommendedCardMetrics {
    static let titleLineLimit = 1
}

/// Reserved loading card shown until Home's activity projection has settled
/// and one stable recommendation is ready. Same fixed height as the ready card
/// so the Home layout never jumps.
struct HomeRecommendedForYouLoadingCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Recommended for You", systemImage: "sparkles")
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
        .cadenceGlassCard(in: CadenceCardShape.rounded, tint: .green)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Recommended for You"))
        .accessibilityValue(Text("Loading..."))
        .accessibilityIdentifier("home.recommendedForYou.loading")
    }
}

/// The one-tap recommendation card between Coach says and Start a Workout.
/// It never starts a workout automatically: Start opens the existing strength
/// review or cardio setup flow, and Another reruns the novelty-aware engine.
/// The card has one standard fixed height; longer workout detail lives behind
/// the upper-right Info button.
struct HomeRecommendedForYouCard: View {
    let recommendation: HomeRecommendation
    let onStart: () -> Void
    let onShowAnother: () -> Void

    @Environment(AppSettings.self) private var settings
    @State private var showInfo = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Label("Recommended for You", systemImage: "sparkles")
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
                .accessibilityIdentifier("home.recommendedForYou.info")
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
                        .lineLimit(HomeRecommendedCardMetrics.titleLineLimit)
                        .accessibilityIdentifier("home.recommendedForYou.title")
                    Label(timeText, systemImage: "clock")
                        .font(CadenceType.caption)
                        .foregroundStyle(CadenceTheme.accentText)
                        .accessibilityIdentifier("home.recommendedForYou.time")
                    Text(recommendation.reason)
                        .font(CadenceType.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .truncationMode(.tail)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                        .accessibilityIdentifier("home.recommendedForYou.reason")
                }
            }

            Spacer(minLength: 0)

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
        .frame(height: CGFloat(LayoutMetrics.recommendedCardHeight), alignment: .topLeading)
        .cadenceGlassCard(in: CadenceCardShape.rounded, tint: .green)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.recommendedForYou")
        .sheet(isPresented: $showInfo) {
            HomeRecommendationDetailSheet(recommendation: recommendation,
                                          timeText: timeText)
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

/// Full recommendation content opened from the card's Info button. Long
/// exercise lists, the complete reason, and context notes live here so the
/// standard Home card never grows or reflows.
struct HomeRecommendationDetailSheet: View {
    let recommendation: HomeRecommendation
    let timeText: String
    let titleText: String

    init(recommendation: HomeRecommendation, timeText: String,
         titleText: String = String(localized: "Recommended for You")) {
        self.recommendation = recommendation
        self.timeText = timeText
        self.titleText = titleText
    }

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: recommendation.symbol)
                            .font(CadenceType.title)
                            .foregroundStyle(CadenceTheme.accentText)
                            .frame(minWidth: 44, minHeight: 44)
                            .background(CadenceTheme.accent.opacity(0.14), in: Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(recommendation.title)
                                .font(CadenceType.title)
                                .fixedSize(horizontal: false, vertical: true)
                            Label(timeText, systemImage: "clock")
                                .font(CadenceType.captionSemibold)
                                .foregroundStyle(CadenceTheme.accentText)
                        }
                    }

                    if case .strength(let routine) = recommendation.choice {
                        if !routine.exerciseSummary.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Workout")
                                    .font(CadenceType.captionSemibold)
                                    .foregroundStyle(.secondary)
                                Text(routine.exerciseSummary)
                                    .font(CadenceType.body)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("home.recommendedForYou.exercises")
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Why this workout")
                            .font(CadenceType.captionSemibold)
                            .foregroundStyle(.secondary)
                        Text(recommendation.reason)
                            .font(CadenceType.body)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let note = recommendation.contextNote, !note.isEmpty {
                        Label(note,
                              systemImage: recommendation.isOutdoor ? "location.fill" : "house.fill")
                            .font(CadenceType.body)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(CGFloat(LayoutMetrics.pagePadding))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle(titleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Close") {
                        dismiss()
                    }
                    .accessibilityIdentifier("home.recommendedForYou.info.close")
                }
            }
        }
        .accessibilityIdentifier("home.recommendedForYou.info.sheet")
    }
}
