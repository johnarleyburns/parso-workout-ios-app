import SwiftUI
import WeatherKit

/// Apple's weather mark with the link to its data sources. Apple requires both
/// wherever its weather is shown (Guideline 5.2.5), so this goes with the
/// conditions and must stay there.
struct HomeWeatherCredit: View {
    @State private var legalPage = URL(string: "https://developer.apple.com/weatherkit/data-source-attribution/")

    var body: some View {
        if let legalPage {
            Link(destination: legalPage) {
                // Apple's logo and the untranslated word are the trademark.
                Text(verbatim: "\u{F8FF} Weather")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .contentShape(Rectangle().inset(by: -12))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: "Apple Weather"))
            .accessibilityIdentifier("home.conditions.weatherCredit")
            .task {
                if let current = try? await WeatherService.shared.attribution { self.legalPage = current.legalPageURL }
            }
        }
    }
}
