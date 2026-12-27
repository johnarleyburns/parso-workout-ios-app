import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Reserved loading card shown until Home's activity projection has settled
/// and one stable recommendation is ready. Same height as the ready card, so
/// nothing below it moves.
struct HomeRecommendedForYouLoadingCard: View {
    /// True while today's scheduled workout is what is loading.
    var isSchedule = false

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            title
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.accentText)
            ProgressView()
                .controlSize(.regular)
                .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget)
        }
        .homeHeroReservedHeight()
        .cadenceCard(.hero)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(Text("Loading..."))
        .accessibilityIdentifier("home.recommendedForYou.loading")
    }

    private var title: Text { isSchedule ? Text("Your Schedule Today") : Text("Recommended for You") }
}

extension View {
    /// Room for a label, a two-line title and a time, at the reader's own text
    /// size. Every card in Home's first slot uses it, loading or ready.
    func homeHeroReservedHeight() -> some View {
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                Text(verbatim: " ").cadenceFont(.captionSemibold)
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text(verbatim: " \n ").cadenceFont(.title)
                    Text(verbatim: " ").cadenceFont(.caption)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .hidden()
            .accessibilityHidden(true)
            self
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: CGFloat(LayoutMetrics.recommendedRowHeight), alignment: .topLeading)
    }

    /// The same height, with the content held to it. The largest text sizes
    /// grow the card instead.
    @ViewBuilder func homeHeroFilledHeight(_ size: DynamicTypeSize) -> some View {
        if size.isAccessibilitySize {
            homeHeroReservedHeight()
        } else {
            Color.clear.homeHeroReservedHeight().overlay(alignment: .topLeading) { self }
        }
    }

    /// The same for the one-line Extra challenge row below it.
    func homeSecondaryReservedHeight() -> some View {
        ZStack(alignment: .leading) {
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text(verbatim: " ").cadenceFont(.captionSemibold)
                Text(verbatim: " ").cadenceFont(.bodySemibold)
                Text(verbatim: " ").cadenceFont(.caption)
            }
            .fixedSize(horizontal: false, vertical: true)
            .hidden()
            .accessibilityHidden(true)
            self
        }
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
    }

    /// Titles keep to the reserved lines; the full title is one tap away. The
    /// largest text sizes are never cut.
    func homeTitleLines(_ lines: Int, _ size: DynamicTypeSize) -> some View {
        lineLimit(size.isAccessibilitySize ? nil : lines)
    }
}

/// The compact recommendation above Start: title and time on the left, the
/// workout icon and a chevron on the right. The whole card opens the
/// Recommended for You screen, where the reason, Start and Another live.
struct HomeRecommendedForYouCard: View {
    let recommendation: HomeRecommendation
    let onStart: () -> Void
    let onShowAnother: () -> Void
    /// Opens the workout itself for review. A summary page in between only for
    /// what has no preview of its own.
    var onPreview: (() -> Void)?

    @Environment(AppSettings.self) private var settings
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showDetails = false

    var body: some View {
        let time = timeText
        Button {
            Haptics.selection()
            if let onPreview { onPreview() } else { showDetails = true }
        } label: {
            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                Text("Recommended for You")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                HStack(alignment: .center, spacing: CadenceTheme.cardSpacing) {
                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        Text(recommendation.title)
                            .cadenceFont(.title)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .homeTitleLines(2, dynamicTypeSize)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("home.recommendedForYou.title")
                        if !time.isEmpty {
                            Text(verbatim: time)
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .homeTitleLines(1, dynamicTypeSize)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("home.recommendedForYou.time")
                        }
                        if !dynamicTypeSize.isAccessibilitySize { filler }
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: recommendation.symbol)
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.accentText)
                        .frame(minWidth: CadenceTheme.hitTarget, minHeight: CadenceTheme.hitTarget)
                        .background(CadenceTheme.accent.opacity(0.14), in: Circle())
                        .accessibilityHidden(true)
                    Image(systemName: "chevron.right")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            .homeHeroFilledHeight(dynamicTypeSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cadenceCard(.hero)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: [String(localized: "Recommended for You"), recommendation.title, time]
            .filter { !$0.isEmpty }.joined(separator: ", ")))
        .accessibilityHint(Text("Opens the recommendation details"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("home.recommendedForYou")
        .contextMenu {
            if onPreview != nil {
                Button("Another", systemImage: "arrow.triangle.2.circlepath", action: onShowAnother)
            }
        }
        .sheet(isPresented: $showDetails) {
            HomeRecommendationDetailSheet(
                recommendation: recommendation,
                timeText: time,
                onStart: onStart,
                onShowAnother: onShowAnother)
        }
    }

    /// The fullest text that fits whole in the room left, or none.
    private var filler: some View {
        ViewThatFits(in: .vertical) {
            ForEach(HomeRecommendationCardText.fillers(for: recommendation), id: \.self) { text in
                Text(verbatim: text)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("home.recommendedForYou.filler")
            }
            Color.clear.frame(height: 0)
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

/// Full recommendation content opened from the card. Exercise lists, the
/// complete reason, context notes, Start and Another live here so the Home
/// card stays compact.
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
        switch recommendation.choice {
        case .strength, .cardio, .yoga: return "Start this Workout"
        case .goalAchieved, .browse: return "Start"
        }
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
                                    Label(primaryActionTitle, systemImage: "play.fill")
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
