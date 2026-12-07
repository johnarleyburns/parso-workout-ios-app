import CadenceFeatures
import Foundation

/// Semantic copy for the pinned next-up dock above the workout controls.
/// Kept out of the SwiftUI view so the solo / partner / edit-first / resting
/// wording is exercised by the headless package tests.
public enum NextUpDockPresenter {

    public struct Presentation: Equatable, Sendable {
        public let title: String
        public let detail: String
        public let buttonTitle: String
        public let isPartner: Bool

        public init(title: String, detail: String, buttonTitle: String, isPartner: Bool) {
            self.title = title
            self.detail = detail
            self.buttonTitle = buttonTitle
            self.isPartner = isPartner
        }
    }

    /// - performerName: nil for the owner, the partner's display name otherwise.
    public static func make(exerciseName: String,
                            setNumber: Int,
                            performerName: String?,
                            loadText: String,
                            reps: Int,
                            action: QuickLogPolicy.Action) -> Presentation {
        let isPartner = performerName != nil
        let title: String
        if performerName == "Me" {
            // The owner's turn in a partner workout: name it, but use natural
            // second-person copy instead of "Me is up".
            title = String(localized: "You're up", bundle: FeatureLocalization.bundle)
        } else if let performerName {
            title = String(localized: "\(performerName) is up", bundle: FeatureLocalization.bundle)
        } else {
            title = String(localized: "\(exerciseName) · set \(setNumber)", bundle: FeatureLocalization.bundle)
        }
        let setText = String(localized: "\(exerciseName) · set \(setNumber)", bundle: FeatureLocalization.bundle)
        let values = "\(loadText) × \(reps)"
        let detail = isPartner ? "\(setText) · \(values)" : values
        let buttonTitle: String
        switch action {
        case .editFirst:
            buttonTitle = String(localized: "Enter set", bundle: FeatureLocalization.bundle)
        case .logNow:
            buttonTitle = isPartner
                ? String(localized: "Log for \(performerName ?? "")", bundle: FeatureLocalization.bundle)
                : String(localized: "Log set", bundle: FeatureLocalization.bundle)
        }
        return Presentation(title: title, detail: detail,
                            buttonTitle: buttonTitle, isPartner: isPartner)
    }

    /// One-line "up next" summary shown inside the rest bar.
    public static func restDetail(exerciseName: String,
                                  setNumber: Int,
                                  performerName: String?,
                                  loadText: String,
                                  reps: Int) -> String {
        let who = performerName.map { "\($0) · " } ?? ""
        return String(localized: "Up next · \(who)set \(setNumber) · \(loadText) × \(reps) · \(exerciseName)",
                      bundle: FeatureLocalization.bundle)
    }
}
