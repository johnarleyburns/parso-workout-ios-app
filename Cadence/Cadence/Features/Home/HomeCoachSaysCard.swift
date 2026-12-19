import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Unified Today coaching card: one true observation, optional current weather,
/// and a single compatible action. Every state renders inside the same
/// synchronously reserved slots so loading, local, weather-enriched, scheduled,
/// resume, saved and unavailable presentations never move the card bottom or
/// the launcher controls below it.
struct HomeCoachSaysCard: View {
    let presentation: HomeCoachPresentation
    var containerWidth: Double = HomeCoachLayout.referenceCardWidth
    let onPrimary: () -> Void
    let onAlternate: () -> Void
    let onViewThisWeek: () -> Void
    let onOpenSourceWorkout: (UUID) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showingWhy = false

    private var metrics: HomeCoachSlotMetrics {
        HomeCoachLayout.metrics(
            containerWidth: containerWidth,
            typeScale: dynamicTypeSize.homeCoachScale,
            isAccessibilitySize: dynamicTypeSize.isAccessibilitySize,
            localeIdentifier: Locale.current.identifier)
    }

    private var isLoading: Bool { presentation.intent == .loading }
    private var contentWidth: Double {
        max(1, containerWidth - metrics.padding * 2)
    }

    var body: some View {
        let metrics = metrics
        VStack(alignment: .leading, spacing: metrics.spacing) {
            headerSlot(metrics)
            previewSlot(metrics)
            rationaleSlot(metrics)
            conditionsSlot(metrics)
            primaryActionSlot(metrics)
        }
        .padding(CGFloat(metrics.padding))
        .frame(maxWidth: .infinity,
               minHeight: CGFloat(metrics.primaryHeight),
               maxHeight: CGFloat(metrics.primaryHeight),
               alignment: .topLeading)
        .background(CadenceTheme.accentSoft,
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .transaction { $0.animation = nil }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.coachSays.slot")
        .sheet(isPresented: $showingWhy) {
            CoachSaysDetailSheet(text: presentation.message,
                                 details: presentation.whyDetails)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: Reserved slots

    private func headerSlot(_ metrics: HomeCoachSlotMetrics) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Image(systemName: "sparkles")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.accentText)
                .accessibilityHidden(true)
            Text("Coach Says")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.accentText)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if !isLoading {
                Button {
                    Haptics.selection()
                    showingWhy = true
                } label: {
                    HStack(spacing: 2) {
                        Text("Why?")
                        Image(systemName: "chevron.right")
                            .cadenceFont(.caption)
                            .accessibilityHidden(true)
                    }
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.coachSays.why")
                .accessibilityHint("Shows the observations and sources behind this message")
            } else {
                Color.clear
                    .frame(width: 64, height: CGFloat(metrics.headerHeight))
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity,
               minHeight: CGFloat(metrics.headerHeight),
               maxHeight: CGFloat(metrics.headerHeight),
               alignment: .center)
    }

    private func previewSlot(_ metrics: HomeCoachSlotMetrics) -> some View {
        Group {
            if let model = previewModel {
                HStack(alignment: .center, spacing: 12) {
                    ZStack {
                        Circle().fill(CadenceTheme.cardBackground)
                        Image(systemName: model.symbol)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.accentText)
                    }
                    .frame(width: CGFloat(metrics.activityIconSize),
                           height: CGFloat(metrics.activityIconSize))
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.title)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        if let detail = model.detail, !detail.isEmpty {
                            Text(detail)
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                }
            } else {
                HStack(alignment: .center, spacing: 12) {
                    Circle()
                        .fill(CadenceTheme.accent.opacity(0.16))
                        .frame(width: CGFloat(metrics.activityIconSize),
                               height: CGFloat(metrics.activityIconSize))
                    VStack(alignment: .leading, spacing: 6) {
                        skeletonBar(width: contentWidth * 0.38, height: 12)
                        skeletonBar(width: contentWidth * 0.52, height: 10)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity,
               minHeight: CGFloat(metrics.previewHeight),
               maxHeight: CGFloat(metrics.previewHeight),
               alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.coachSays.preview")
    }

    private func rationaleSlot(_ metrics: HomeCoachSlotMetrics) -> some View {
        ZStack(alignment: .topLeading) {
            if isLoading {
                VStack(alignment: .leading, spacing: 8) {
                    skeletonBar(width: contentWidth * 0.58, height: 12)
                    if metrics.rationaleLines > 2 {
                        skeletonBar(width: contentWidth * 0.40, height: 12)
                    }
                }
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            } else {
                Text(presentation.message)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .lineLimit(metrics.rationaleLines)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("home.coachSays.text")
            }
        }
        .frame(maxWidth: .infinity,
               minHeight: CGFloat(metrics.rationaleHeight),
               maxHeight: CGFloat(metrics.rationaleHeight),
               alignment: .topLeading)
    }

    private func conditionsSlot(_ metrics: HomeCoachSlotMetrics) -> some View {
        Group {
            if isLoading {
                skeletonBar(width: contentWidth * 0.35, height: 10)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            } else if let weather = presentation.weather {
                weatherRow(weather)
            } else {
                Color.clear
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity,
               minHeight: CGFloat(metrics.conditionsHeight),
               maxHeight: CGFloat(metrics.conditionsHeight),
               alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.coachSays.conditions")
    }

    private func primaryActionSlot(_ metrics: HomeCoachSlotMetrics) -> some View {
        ZStack {
            if !isLoading, !presentation.actionTitle.isEmpty, presentation.mainRoute != nil {
                Button {
                    Haptics.selection()
                    onPrimary()
                } label: {
                    Text(presentation.actionTitle)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: CGFloat(metrics.actionHeight))
                }
                .buttonStyle(CadencePrimaryButtonStyle(minHeight: metrics.actionHeight))
                .frame(maxWidth: .infinity,
                       minHeight: CGFloat(metrics.actionHeight),
                       maxHeight: CGFloat(metrics.actionHeight))
                .accessibilityIdentifier("home.coachSays.action")
            } else {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(CadenceTheme.accent.opacity(0.16))
                    .frame(height: CGFloat(metrics.actionHeight))
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity,
               minHeight: CGFloat(metrics.actionHeight),
               maxHeight: CGFloat(metrics.actionHeight))
    }

    private func skeletonBar(width: Double, height: Double) -> some View {
        Capsule()
            .fill(CadenceTheme.accent.opacity(0.14))
            .frame(width: max(1, CGFloat(width)), height: CGFloat(height))
    }

    // MARK: Content helpers

    private struct PreviewModel {
        let symbol: String
        let title: String
        let detail: String?
    }

    private var previewModel: PreviewModel? {
        guard !isLoading, let route = presentation.mainRoute else { return nil }
        switch route {
        case .recommendation(let recommendation):
            return PreviewModel(symbol: recommendation.symbol,
                                title: recommendation.title,
                                detail: nil)
        case .scheduledOccurrence:
            let row = presentation.supportingRows.first
            return PreviewModel(symbol: "calendar",
                                title: row?.title ?? presentation.actionTitle,
                                detail: row?.detail)
        case .resumeStrength:
            return PreviewModel(symbol: "play.fill",
                                title: presentation.actionTitle, detail: nil)
        case .openOnWatch:
            return PreviewModel(symbol: "applewatch",
                                title: presentation.actionTitle, detail: nil)
        case .workoutSummary:
            return PreviewModel(symbol: "checkmark.circle.fill",
                                title: presentation.actionTitle, detail: nil)
        case .viewThisWeek:
            return PreviewModel(symbol: "chart.bar.fill",
                                title: presentation.actionTitle, detail: nil)
        case .browseRoutines:
            return PreviewModel(symbol: "list.bullet",
                                title: presentation.actionTitle, detail: nil)
        case .findExercises:
            return PreviewModel(symbol: "magnifyingglass",
                                title: presentation.actionTitle, detail: nil)
        }
    }

    private func weatherRow(_ weather: HomeCoachWeatherDisplay) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Image(systemName: weather.symbolName)
                .cadenceFont(.captionSemibold)
                .foregroundStyle(weather.isUnsafe ? CadenceTheme.warning : CadenceTheme.achievement)
                .accessibilityHidden(true)
            Text(weatherText(weather))
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .lineLimit(1)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text("Apple Weather")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(weather.accessibilityLabel))
        .accessibilityIdentifier("home.coachSays.weather")
    }

    private func weatherText(_ weather: HomeCoachWeatherDisplay) -> String {
        if let temperature = weather.temperatureText {
            return "\(weather.conditionText) · \(temperature)"
        }
        return weather.conditionText
    }
}
