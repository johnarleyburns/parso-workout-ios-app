import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    /// Presents the optional distance-goal chooser before a run/walk/cycle (batch 8).
    /// A fresh start clears any prior goal; the chooser sets it (or leaves it nil).
    func startOutdoorWithGoal(_ type: CardioType, recommendation: CoachSession? = nil,
                              preset: CardioStartPreset? = nil) {
        cardioRecommendation = recommendation
        cardioStartPreset = preset
        otherCardioTitle = nil
        outdoorGoalMeters = nil
        pendingCardioWarmupMinutes = 0
        pendingCardioCooldownMinutes = 0
        pendingSwimAfterCardioStart = false
        cardioGoalFor = type
    }

    /// Redesigned Cardio start handoff: the selection screen carries the chosen
    /// activity, custom title, interval plan, and optional guided phases.
    func startCardioFromStart(type: CardioType, customTitle: String?, goalMeters: Double?,
                              indoors: Bool, mode: CardioTrainingMode,
                              interval: CardioIntervalSelection,
                              warmupMinutes: Int, cooldownMinutes: Int) {
        pendingCardioWarmupMinutes = warmupMinutes
        pendingCardioCooldownMinutes = cooldownMinutes
        if type == .swim && mode == .steady {
            cardioGoalFor = nil
            pendingSwimAfterCardioStart = true
            return
        }
        startCardioSetup(type: type, goalMeters: goalMeters, indoors: indoors,
                         mode: mode, intervalProtocolID: interval.protocolID,
                         customTitle: customTitle,
                         intervalOverride: interval.customPlan)
    }

    /// A triathlon owns the phone's one live workout from the swim to the finish.
    func startRace(_ setup: PhoneRaceSetup) {
        guard active.liveWorkout.active == nil,
              case .granted = active.liveWorkout.requestStart(
                intent: LiveWorkoutStartIntent(kind: .outdoorCardio(id: setup.id, type: setup.kind.legs[0]),
                                               routePayload: setup.kind.rawValue, origin: .homeStart),
                descriptorName: MultisportResult.name(setup.kind)) else {
            showWorkoutConflict = true
            return
        }
        Task { @MainActor in
            await Task.yield()
            phoneRace = setup
        }
    }

    func handleCardioGoalDismiss() {
        guard pendingSwimAfterCardioStart else { return }
        pendingSwimAfterCardioStart = false
        Task { @MainActor in
            await Task.yield()
            swimEntry = .ready
            begin(.swim)
        }
    }

    /// "Other Cardio" chosen (feedback batch 6 item 3): stash its description, then
    /// route to the shared cardio setup for either steady state or intervals.
    func startOtherCardio(description: String, gps: Bool,
                          mode: CardioTrainingMode = .steady,
                          intervalProtocolID: String = IntervalProtocolCatalog.fallbackID) {
        outdoorGoalMeters = nil   // Other Cardio carries no distance goal.
        cardioTracksGPS = nil
        pendingCardioWarmupMinutes = 0
        pendingCardioCooldownMinutes = 0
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
                          usesGPSOverride: Bool? = nil,
                          intervalOverride: IntervalPlan? = nil) {
        outdoorGoalMeters = goalMeters
        cardioGoalFor = nil
        cardioTracksGPS = indoors ? false : nil
        if let customTitle, !customTitle.isEmpty {
            otherCardioTitle = customTitle
        } else if type != .other {
            otherCardioTitle = nil
        }
        if mode == .intervals {
            if intervalOverride == nil {
                settings.lastIntervalProtocolID = intervalProtocolID
            }
            let plan = intervalOverride
                ?? CardioIntervalSelection(storedID: intervalProtocolID).plan
            // saveType: type for every modality; the Boxing plan saves as boxing.
            let saveType: CardioType = plan.name == "Boxing" ? .boxing : type
            begin(.interval(IntervalLaunch(
                plan: plan,
                saveType: saveType,
                usesGPS: usesGPSOverride ?? (type.usesGPS && !indoors),
                goalMeters: goalMeters,
                customTitle: otherCardioTitle)))
        } else {
            begin(indoors ? .timer(type) : .outdoor(type))
        }
    }
}
