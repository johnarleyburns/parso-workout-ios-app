import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Unified Today coaching card: one immutable preview, optional current weather,
/// and a single compatible action inside synchronously reserved slots.
struct HomeCoachSaysCard: View {
    let presentation: HomeCoachPresentation
    var containerWidth: Double = HomeCoachLayout.referenceCardWidth
    let onPrimary: () -> Void
    let onAlternate: () -> Void
    let onViewThisWeek: () -> Void
    let onOpenSourceWorkout: (UUID) -> Void
    var onEnableWeather: () -> Void = {}
    var onOpenWeatherSettings: () -> Void = {}
    var onRetryWeather: () -> Void = {}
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
    private func contentWidth(_ metrics: HomeCoachSlotMetrics) -> Double {
        max(1, containerWidth - metrics.padding * 2)
    }
    private var preview: HomeCoachPreview? { isLoading ? nil : presentation.preview }
    private var rationaleText: String {
        preview?.rationale ?? presentation.message
    }
    private var actionTitle: String {
        preview?.actionTitle ?? presentation.actionTitle
    }
    private var actionSymbol: String {
        preview?.actionSymbol ?? "sparkles"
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
            CoachSaysDetailSheet(text: rationaleText,
                                 details: whyDetails)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var whyDetails: [String] {
        var details = presentation.whyDetails
        if let preview, !preview.evidence.isEmpty {
            for line in preview.evidence where !details.contains(line) {
                details.append(line)
            }
        }
        return details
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
            if let preview {
                HStack(alignment: .center, spacing: 12) {
                    ZStack {
                        Circle().fill(CadenceTheme.cardBackground)
                        Image(systemName: preview.symbol)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.accentText)
                    }
                    .frame(width: CGFloat(metrics.activityIconSize),
                           height: CGFloat(metrics.activityIconSize))
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(preview.title)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        if let summary = preview.summary, !summary.isEmpty {
                            Text(summary)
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
                        skeletonBar(width: contentWidth(metrics) * 0.38, height: 12)
                        skeletonBar(width: contentWidth(metrics) * 0.52, height: 10)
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
                    skeletonBar(width: contentWidth(metrics) * 0.58, height: 12)
                    if metrics.rationaleLines > 2 {
                        skeletonBar(width: contentWidth(metrics) * 0.40, height: 12)
                    }
                }
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            } else {
                Text(rationaleText)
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
                skeletonBar(width: contentWidth(metrics) * 0.35, height: 10)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            } else if let weather = presentation.weather {
                weatherRow(weather)
            } else {
                conditionsStatusRow(metrics)
            }
        }
        .frame(maxWidth: .infinity,
               minHeight: CGFloat(metrics.conditionsHeight),
               maxHeight: CGFloat(metrics.conditionsHeight),
               alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.coachSays.conditions")
    }

    @ViewBuilder
    private func conditionsStatusRow(_ metrics: HomeCoachSlotMetrics) -> some View {
        switch presentation.weatherStatus {
        case .disabled:
            Button {
                Haptics.selection()
                onEnableWeather()
            } label: {
                Text("Weather off · Enable")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minHeight: CGFloat(metrics.conditionsHeight))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.coachSays.conditions.enable")
        case .denied:
            Button {
                Haptics.selection()
                onOpenWeatherSettings()
            } label: {
                Text("Weather access off · Settings")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minHeight: CGFloat(metrics.conditionsHeight))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.coachSays.conditions.settings")
        case .checking:
            Text("Checking conditions")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityIdentifier("home.coachSays.conditions.checking")
        case .unavailable:
            Button {
                Haptics.selection()
                onRetryWeather()
            } label: {
                Text("Weather unavailable · Retry")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minHeight: CGFloat(metrics.conditionsHeight))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.coachSays.conditions.retry")
        case .hidden, .available:
            Color.clear
                .accessibilityHidden(true)
                .allowsHitTesting(false)
        }
    }

    private func primaryActionSlot(_ metrics: HomeCoachSlotMetrics) -> some View {
        ZStack {
            if !isLoading, !actionTitle.isEmpty, presentation.mainRoute != nil {
                Button {
                    Haptics.selection()
                    onPrimary()
                } label: {
                    Label {
                        Text(actionTitle)
                            .lineLimit(1)
                    } icon: {
                        Image(systemName: actionSymbol)
                            .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, minHeight: CGFloat(metrics.actionHeight))
                }
                .buttonStyle(CadencePrimaryButtonStyle(minHeight: metrics.actionHeight))
                .frame(maxWidth: .infinity,
                       minHeight: CGFloat(metrics.actionHeight),
                       maxHeight: CGFloat(metrics.actionHeight))
                .accessibilityIdentifier("home.coachSays.action")
                .accessibilityLabel(Text(actionTitle))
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
