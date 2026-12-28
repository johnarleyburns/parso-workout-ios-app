import SwiftUI
import UIKit
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// Today's date and current conditions, above the recommendation.
struct HomeConditionsRow: View {
    let dateText: String
    let content: HomeConditionsContent
    let onEnable: () -> Void
    let onOpenSettings: () -> Void
    let onRetry: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        rows
        // Lines up with the text inside the cards below.
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.conditions")
    }

    /// The date and the weather always share one text size: both full size, then
    /// both a step smaller, then full size with just the temperature. The icon and
    /// the VoiceOver label still say the condition.
    @ViewBuilder
    private var rows: some View {
        switch content {
        case .weather(let display):
            let full = HomeConditionsPresenter.weatherText(display)
            if dynamicTypeSize.isAccessibilitySize {
                row(.bodySemibold) { weather(full, display: display, role: .bodySemibold) }
            } else {
                ViewThatFits(in: .horizontal) {
                    row(.bodySemibold) { weather(full, display: display, role: .bodySemibold) }
                    row(.captionSemibold) { weather(full, display: display, role: .captionSemibold) }
                    row(.bodySemibold) {
                        weather(display.temperatureText ?? full, display: display, role: .bodySemibold)
                    }
                }
            }
        default:
            row(.bodySemibold) { status }
        }
    }

    private func row<Trailing: View>(_ role: CadenceFontRole,
                                     @ViewBuilder trailing: () -> Trailing) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CadenceTheme.rowTextGap))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CadenceTheme.rowGap))
        return layout {
            Text(verbatim: dateText)
                .cadenceFont(role)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
                .accessibilityIdentifier("home.conditions.date")
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
            trailing()
        }
    }

    private func weather(_ text: String, display: HomeCoachWeatherDisplay,
                         role: CadenceFontRole) -> some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        return VStack(alignment: isLarge ? .leading : .trailing, spacing: 0) {
            weatherLabel(text, display: display)
                .cadenceFont(role)
                .lineLimit(isLarge ? nil : 1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: display.accessibilityLabel))
                .accessibilityIdentifier("home.conditions.weather")
            HomeWeatherCredit()
        }
    }

    @ViewBuilder
    private var status: some View {
        switch content {
        case .weather:
            EmptyView()
        case .enable:
            action("Weather off · Enable", identifier: "home.conditions.enable", perform: onEnable)
        case .openSettings:
            action("Weather access off · Settings", identifier: "home.conditions.settings",
                   perform: onOpenSettings)
        case .checking:
            Text("Checking conditions")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityIdentifier("home.conditions.checking")
        case .retry:
            action("Weather unavailable · Retry", identifier: "home.conditions.retry", perform: onRetry)
        }
    }

    private func weatherLabel(_ text: String, display: HomeCoachWeatherDisplay) -> some View {
        Label {
            Text(verbatim: text).foregroundStyle(CadenceTheme.textPrimary)
        } icon: {
            Image(systemName: display.symbolName)
                .foregroundStyle(display.isUnsafe ? CadenceTheme.warning : CadenceTheme.achievement)
        }
    }

    private func action(_ title: LocalizedStringKey, identifier: String,
                        perform: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            perform()
        } label: {
            Text(title)
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(minHeight: CadenceTheme.hitTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

extension HomeView {
    static let weatherDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEEMMMd")
        return f
    }()

    /// Abbreviated date shown beside the weather on Today.
    var weatherDateText: String { Self.weatherDateFormatter.string(from: .now) }

    var homeConditionsRow: some View {
        let display = HomeWeatherEligibility.display(
            snapshot: recommendationState.weather,
            cachedAt: homeCoachWeatherCachedAt,
            now: Date(),
            preferenceEnabled: settings.useWeatherForCoach,
            authorized: HomeWeatherProvider.shared.isWeatherAuthorized(),
            unit: settings.unit)
        #if DEBUG
        if let sample = PhoneStorePicture.sampleWeather {
            return conditionsRow(HomeWeatherEligibility.display(
                snapshot: sample, cachedAt: Date(), now: Date(), preferenceEnabled: true,
                authorized: true, unit: settings.unit))
        }
        #endif
        return conditionsRow(display)
    }

    private func conditionsRow(_ display: HomeCoachWeatherDisplay?) -> some View {
        HomeConditionsRow(
            dateText: weatherDateText,
            content: HomeConditionsPresenter.content(display: display, status: homeCoachWeatherStatus),
            onEnable: { path.append(HomeRoute.coachInsightsSettings) },
            onOpenSettings: {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            },
            onRetry: { retryHomeWeather() })
    }
}
