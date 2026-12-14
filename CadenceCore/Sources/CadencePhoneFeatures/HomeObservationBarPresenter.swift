import Foundation
import CadenceFeatures
import CadenceWorkoutFeatures

/// The compact Home band under Yoga. It deliberately shows only the highest
/// priority observation's title; the sheet renders the full cited list.
public struct HomeObservationBarPresentation: Equatable, Sendable {
    public let title: String
    public let subtitle: String
    public let count: Int

    public var isEmpty: Bool { count == 0 }

    public init(title: String, subtitle: String, count: Int) {
        self.title = title
        self.subtitle = subtitle
        self.count = count
    }
}

public enum HomeObservationBarPresenter {
    public static func make(suggestions: [HomeSuggestion]) -> HomeObservationBarPresentation {
        HomeObservationBarPresentation(
            title: {
                #if os(Linux)
                "Observations"
                #else
                String(localized: "Observations", bundle: FeatureLocalization.bundle)
                #endif
            }(),
            subtitle: suggestions.first?.title ?? {
                #if os(Linux)
                "No new observations"
                #else
                String(localized: "No new observations", bundle: FeatureLocalization.bundle)
                #endif
            }(),
            count: suggestions.count)
    }
}
