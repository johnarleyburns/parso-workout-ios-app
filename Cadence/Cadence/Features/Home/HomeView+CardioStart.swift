import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    /// Presents the optional distance-goal chooser before a run/walk/cycle (batch 8).
    /// A fresh start clears any prior goal; the chooser sets it (or leaves it nil).
    func startOutdoorWithGoal(_ type: CardioType, recommendation: CoachSession? = nil) {
        cardioRecommendation = recommendation
        otherCardioTitle = nil
        outdoorGoalMeters = nil
        cardioGoalFor = type
    }

    /// "Other Cardio" chosen (feedback batch 6 item 3): stash its description, then
    /// route to the shared cardio setup for either steady state or intervals.
    func startOtherCardio(description: String, gps: Bool,
                          mode: CardioTrainingMode = .steady,
                          intervalProtocolID: String = IntervalProtocolCatalog.fallbackID) {
        outdoorGoalMeters = nil   // Other Cardio carries no distance goal.
        cardioTracksGPS = nil
        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
        otherCardioTitle = trimmed.isEmpty ? nil : trimmed
        startCardioSetup(type: .other, goalMeters: nil, indoors: !gps,
                         mode: mode, intervalProtocolID: intervalProtocolID,
                         customTitle: otherCardioTitle, usesGPSOverride: gps)
    }

    /// One route for the shared cardio setup screen, whichever type opened it.
    /// Steady state keeps the existing recorder; Intervals launches the interval
    /// runner with the same modality (and GPS/map when outdoors).
    func startCardioSetup(type: CardioType, goalMeters: Double?, indoors: Bool,
                          mode: CardioTrainingMode, intervalProtocolID: String,
                          customTitle: String? = nil,
                          usesGPSOverride: Bool? = nil) {
        outdoorGoalMeters = goalMeters
        cardioGoalFor = nil
        cardioTracksGPS = indoors ? false : nil
        if let customTitle, !customTitle.isEmpty { otherCardioTitle = customTitle }
        if mode == .intervals {
            settings.lastIntervalProtocolID = intervalProtocolID
            let intervalLaunchValue = IntervalLaunch(
                plan: CardioIntervalSelection(storedID: intervalProtocolID).plan,
                saveType: type,
                captureHR: captureHR,
                usesGPS: usesGPSOverride ?? (type.usesGPS && !indoors),
                goalMeters: goalMeters,
                customTitle: otherCardioTitle)
            if cardioSetupAfterHR {
                cardioSetupAfterHR = false
                launch(.interval(intervalLaunchValue))
            } else {
                begin(.interval(intervalLaunchValue))
            }
        } else {
            let kind: PendingWorkout.Kind = indoors ? .timer(type) : .outdoor(type)
            if cardioSetupAfterHR {
                cardioSetupAfterHR = false
                launch(kind)
            } else {
                begin(kind)
            }
        }
    }
}
