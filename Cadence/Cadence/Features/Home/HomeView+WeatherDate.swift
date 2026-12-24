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
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CadenceTheme.rowTextGap))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CadenceTheme.rowGap))
        layout {
            Text(verbatim: dateText)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .accessibilityIdentifier("home.conditions.date")
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
            weather
        }
        // Lines up with the text inside the cards below.
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.conditions")
    }

    @ViewBuilder
    private var weather: some View {
        switch content {
        case .weather(let display):
            Label {
                Text(verbatim: HomeConditionsPresenter.weatherText(display))
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: display.symbolName)
                    .foregroundStyle(display.isUnsafe ? CadenceTheme.warning : CadenceTheme.achievement)
            }
            .cadenceFont(.bodySemibold)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: display.accessibilityLabel))
            .accessibilityIdentifier("home.conditions.weather")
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
        return HomeConditionsRow(
            dateText: weatherDateText,
            content: HomeConditionsPresenter.content(display: display, status: homeCoachWeatherStatus),
            onEnable: { path.append(HomeRoute.coachInsightsSettings) },
            onOpenSettings: {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            },
            onRetry: { retryHomeWeather() })
    }
}
