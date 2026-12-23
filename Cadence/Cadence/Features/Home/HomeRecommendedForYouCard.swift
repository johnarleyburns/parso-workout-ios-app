import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Reserved loading card shown until Home's activity projection has settled
/// and one stable recommendation is ready. Same minimum height as the ready
/// card so the Home layout never jumps.
struct HomeRecommendedForYouLoadingCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Label("Recommended for You", systemImage: "sparkles")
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
        .frame(height: CGFloat(LayoutMetrics.recommendedCardHeight), alignment: .topLeading)
        .cadenceCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Recommended for You"))
        .accessibilityValue(Text("Loading..."))
        .accessibilityIdentifier("home.recommendedForYou.loading")
    }
}

/// The one-tap recommendation hero above Start a Workout.
/// It never starts a workout automatically: Start opens the existing strength
/// review or cardio setup flow, and Another reruns the novelty-aware engine.
/// Longer detail lives behind the Info button.
struct HomeRecommendedForYouCard: View {
    let recommendation: HomeRecommendation
    let onStart: () -> Void
    let onShowAnother: () -> Void

    @Environment(AppSettings.self) private var settings
    @State private var showInfo = false

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack(alignment: .center, spacing: 8) {
                Label("Recommended for You", systemImage: "sparkles")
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
                .accessibilityIdentifier("home.recommendedForYou.info")
            }

            Button {
                Haptics.selection()
                onStart()
            } label: {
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
                            .accessibilityIdentifier("home.recommendedForYou.title")
                        Label(timeText, systemImage: "clock")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.accentText)
                            .accessibilityIdentifier("home.recommendedForYou.time")
                        Text(recommendation.reason)
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .layoutPriority(1)
                            .accessibilityIdentifier("home.recommendedForYou.reason")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.recommendedForYou.open")

            HStack(spacing: 10) {
                Button(action: onStart) {
                    Label("Start", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle())
                .accessibilityIdentifier("home.recommendedForYou.start")

                Button(action: onShowAnother) {
                    Label("Another", systemImage: "arrow.triangle.2.circlepath")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .accessibilityIdentifier("home.recommendedForYou.another")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: CGFloat(LayoutMetrics.recommendedCardHeight), alignment: .topLeading)
        .cadenceCard(.hero)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.recommendedForYou")
        .sheet(isPresented: $showInfo) {
            HomeRecommendationDetailSheet(
                recommendation: recommendation,
                timeText: timeText,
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

/// Full recommendation content opened from the card's Info button. Long
/// exercise lists, the complete reason, and context notes live here so the
/// standard Home card never grows or reflows.
struct HomeRecommendationDetailSheet: View {
    let recommendation: HomeRecommendation
    let timeText: String
    let titleText: String
    let onStart: (() -> Void)?
    let onShowAnother: (() -> Void)?

    init(recommendation: HomeRecommendation, timeText: String,
         titleText: String = String(localized: "Recommended for You"),
         onStart: (() -> Void)? = nil,
         onShowAnother: (() -> Void)? = nil) {
        self.recommendation = recommendation
        self.timeText = timeText
        self.titleText = titleText
        self.onStart = onStart
        self.onShowAnother = onShowAnother
    }

    @Environment(\.dismiss) private var dismiss

    private var primaryActionTitle: LocalizedStringKey {
        if case .strength = recommendation.choice { return "Choose this Workout" }
        return "Start"
    }

    private var primaryActionSymbol: String {
        if case .strength = recommendation.choice { return "checkmark" }
        return "play.fill"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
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
                                .fixedSize(horizontal: false, vertical: true)
                            Label(timeText, systemImage: "clock")
                                .cadenceFont(.captionSemibold)
                                .foregroundStyle(CadenceTheme.accentText)
                        }
                    }

                    if case .strength(let routine) = recommendation.choice {
                        if !routine.exerciseSummary.isEmpty {
                            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                                Text("Workout")
                                    .cadenceFont(.captionSemibold)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                Text(routine.exerciseSummary)
                                    .cadenceFont(.body)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("home.recommendedForYou.exercises")
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        Text("Why this workout")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                        Text(recommendation.reason)
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let note = recommendation.contextNote, !note.isEmpty {
                        Label(note,
                              systemImage: recommendation.isOutdoor ? "location.fill" : "house.fill")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if onStart != nil || onShowAnother != nil {
                        VStack(spacing: CadenceTheme.cardSpacing) {
                            if let onStart {
                                Button {
                                    dismiss()
                                    onStart()
                                } label: {
                                    Label(primaryActionTitle, systemImage: primaryActionSymbol)
                                }
                                .buttonStyle(CadencePrimaryButtonStyle())
                                .accessibilityIdentifier("home.recommendedForYou.detail.start")
                            }
                            if let onShowAnother {
                                Button {
                                    dismiss()
                                    onShowAnother()
                                } label: {
                                    Label("Another", systemImage: "arrow.triangle.2.circlepath")
                                }
                                .buttonStyle(CadenceSecondaryButtonStyle())
                                .accessibilityIdentifier("home.recommendedForYou.detail.another")
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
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
