import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Today's hero card (SPEC §4.1): accent-tinted, radius 28. It renders the
/// existing settled `HomeCoachPresentation` preview and rationale; every action
/// still routes through the same existing coach route and weather controls.
struct HomeCoachSaysCard: View {
    let presentation: HomeCoachPresentation
    var containerWidth: Double = HomeCoachLayout.referenceCardWidth
    var coachSaysEnabled: Bool = true
    /// Abbreviated day shown at the trailing edge of the weather row,
    /// replacing the old weather-service attribution.
    var dateText: String = ""
    let onPrimary: () -> Void
    let onAlternate: () -> Void
    let onViewThisWeek: () -> Void
    let onOpenSourceWorkout: (UUID) -> Void
    var onWhy: (() -> Void)? = nil
    var onEnableWeather: () -> Void = {}
    var onOpenWeatherSettings: () -> Void = {}
    var onRetryWeather: () -> Void = {}
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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
    private var preview: HomeCoachPreview? {
        isLoading ? nil : presentation.preview
    }

    var body: some View {
        let metrics = metrics
        let hero = RedesignTodayHeroPresenter.make(presentation: presentation,
                                           coachSaysEnabled: coachSaysEnabled)
        VStack(alignment: .leading, spacing: CGFloat(metrics.spacing)) {
            headerSlot(hero)
            previewSlot(hero, metrics: metrics)
            rationaleSlot(hero, metrics: metrics)
            conditionsSlot(metrics)
            primaryActionSlot(hero, metrics: metrics)
        }
        .padding(CGFloat(metrics.padding))
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(CadenceTheme.accentSoft,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.heroRadius,
                                         style: .continuous))
        .transaction { $0.animation = nil }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.coachSays.slot")
    }

    // MARK: Slots

    private func headerSlot(_ hero: TodayHeroDisplay) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Text(verbatim: hero.eyebrow)
                .textCase(.uppercase)
                .tracking(CadenceTheme.sectionLabelTracking)
                .cadenceFont(.sectionLabel)
                .foregroundStyle(CadenceTheme.strength)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if isLoading {
                Color.clear
                    .frame(minHeight: CadenceTheme.hitTarget)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func previewSlot(_ hero: TodayHeroDisplay,
                             metrics: HomeCoachSlotMetrics) -> some View {
        Group {
            if let preview {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: preview.title)
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("home.coachSays.previewTitle")
                    if let summary = hero.detail, !summary.isEmpty {
                        Text(verbatim: summary)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    skeletonBar(width: contentWidth(metrics) * 0.38, height: 12)
                    skeletonBar(width: contentWidth(metrics) * 0.52, height: 10)
                }
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.coachSays.preview")
    }

    private func rationaleSlot(_ hero: TodayHeroDisplay,
                               metrics: HomeCoachSlotMetrics) -> some View {
        Group {
            if isLoading {
                VStack(alignment: .leading, spacing: 8) {
                    skeletonBar(width: contentWidth(metrics) * 0.58, height: 12)
                    skeletonBar(width: contentWidth(metrics) * 0.40, height: 12)
                }
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            } else if let rationale = hero.rationale {
                // Inline small-text "Why?" at the end of the rationale line
                // (never a separate trailing column). The link is handled by
                // OpenURLAction so it keeps the same why route and haptic.
                Text(rationaleText(rationale, showsWhy: hero.showsWhy))
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .tint(CadenceTheme.strength)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("home.coachSays.text")
                    .accessibilityAction(named: Text("Why?")) {
                        guard hero.showsWhy else { return }
                        Haptics.selection()
                        onWhy?()
                    }
                    .environment(\.openURL, OpenURLAction { url in
                        guard url.scheme == "cladiron", url.host == "why" else {
                            return .systemAction
                        }
                        Haptics.selection()
                        onWhy?()
                        return .handled
                    })
            } else if hero.showsWhy {
                Button {
                    Haptics.selection()
                    onWhy?()
                } label: {
                    Text("Why?")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.strength)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.coachSays.why")
                .accessibilityHint("Shows the rationale and sources behind this workout")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func rationaleText(_ rationale: String, showsWhy: Bool) -> AttributedString {
        var text = AttributedString(rationale)
        text.foregroundColor = CadenceTheme.textPrimary
        if showsWhy, let url = URL(string: "cladiron://why") {
            var why = AttributedString(" Why?")
            why.font = CadenceType.captionSemibold
            why.foregroundColor = CadenceTheme.strength
            why.link = url
            text.append(why)
        }
        return text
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
        .frame(maxWidth: .infinity, alignment: .leading)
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

    private func primaryActionSlot(_ hero: TodayHeroDisplay,
                                   metrics: HomeCoachSlotMetrics) -> some View {
        Group {
            if hero.showsAction {
                Button {
                    Haptics.selection()
                    onPrimary()
                } label: {
                    Label {
                        Text(verbatim: hero.actionTitle)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.center)
                    } icon: {
                        Image(systemName: hero.actionSymbol)
                            .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, minHeight: CGFloat(metrics.actionHeight))
                }
                .buttonStyle(CadencePrimaryButtonStyle(
                    minHeight: max(Double(CadenceTheme.primaryButtonHeight), metrics.actionHeight)))
                .accessibilityIdentifier("home.coachSays.action")
                .accessibilityLabel(Text(verbatim: hero.actionTitle))
            } else {
                Color.clear
                    .frame(minHeight: CadenceTheme.hitTarget)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func skeletonBar(width: Double, height: Double) -> some View {
        Capsule()
            .fill(CadenceTheme.strength.opacity(0.14))
            .frame(width: max(1, CGFloat(width)), height: CGFloat(height))
    }

    private func weatherRow(_ weather: HomeCoachWeatherDisplay) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Image(systemName: weather.symbolName)
                .cadenceFont(.captionSemibold)
                .foregroundStyle(weather.isUnsafe ? CadenceTheme.warning : CadenceTheme.achievement)
                .accessibilityHidden(true)
            Text(verbatim: weatherText(weather))
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if !dateText.isEmpty {
                Text(verbatim: dateText)
                    .textCase(.uppercase)
                    .tracking(CadenceTheme.sectionLabelTracking)
                    .cadenceFont(.sectionLabel)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: weather.accessibilityLabel))
        .accessibilityIdentifier("home.coachSays.weather")
    }

    private func weatherText(_ weather: HomeCoachWeatherDisplay) -> String {
        if let temperature = weather.temperatureText {
            return "\(weather.conditionText) · \(temperature)"
        }
        return weather.conditionText
    }
}
