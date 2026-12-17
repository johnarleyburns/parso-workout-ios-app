import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchRootView {
    /// Starts a planned cardio row. A rich interval payload — or a legacy
    /// HIIT/boxing row — opens the interval runner under the chosen modality;
    /// everything else keeps the existing steady recorder.
    func startPlannedCardio(_ session: WatchSync.TodayPlan.Session) {
        let ct = cardioType(from: session.cardioType)
        let richCardio = session.planPayload?.cardio.first
        let provenance = WatchScheduledOccurrenceProvenance(session: session)
        if let data = richCardio?.intervalPlanData,
           let plan = try? JSONDecoder().decode(IntervalPlan.self, from: data) {
            let base = WorkoutConfigurationSpec(for: ct.rawValue)
            let spec = WorkoutConfigurationSpec(
                kind: base.kind, location: base.location,
                plannedDurationSeconds: richCardio?.durationSeconds ?? session.durationMinutes.map { $0 * 60 },
                targetZone: richCardio?.targetZone ?? session.zone,
                trainingMode: .intervals)
            activeIntervalSession = ActiveIntervalSession(
                plan: plan, kind: ct.displayName, type: ct, spec: spec,
                scheduledOccurrence: provenance)
        } else if ct == .hiit || ct == .boxing {
            let model = intervalSetupModel(kind: ct.displayName)
            activeIntervalSession = ActiveIntervalSession(
                plan: model.intervalPlan(), kind: ct.displayName, type: ct,
                scheduledOccurrence: provenance)
        } else {
            let duration = richCardio?.durationSeconds ?? session.durationMinutes.map { $0 * 60 }
            let zone = richCardio?.targetZone ?? session.zone
            let spec = WorkoutConfigurationSpec(
                for: ct.rawValue,
                plannedDurationSeconds: duration,
                targetZone: zone)
            if ct == .swim {
                plannedSwimSpec = spec
                plannedSwimOccurrence = provenance
            } else {
                startConfiguredCardio(ct, spec: spec, scheduledOccurrence: provenance)
            }
        }
    }

    /// Explicit Start from the cardio Suggest review: builds a new workout from the phone's suggestion.
    func startSuggestedCardio(_ suggestion: CardioSuggestion) {
        let ct = suggestion.type
        if let protocolID = suggestion.protocolID {
            let spec = WorkoutConfigurationSpec(
                for: ct.rawValue,
                plannedDurationSeconds: suggestion.durationMinutes * 60,
                trainingMode: .intervals,
                intervalProtocolID: protocolID)
            let plan = IntervalProtocolCatalog.option(id: protocolID).plan
            activeIntervalSession = ActiveIntervalSession(
                plan: plan, kind: ct.displayName, type: ct, spec: spec)
        } else {
            let spec = WorkoutConfigurationSpec(for: ct.rawValue,
                                                plannedDurationSeconds: suggestion.durationMinutes * 60,
                                                targetZone: nil)
            if ct == .swim { plannedSwimSpec = spec } else { startConfiguredCardio(ct, spec: spec) }
        }
    }

    @ViewBuilder
    func cardioSetupView(for ct: CardioType) -> some View {
        let kind = ct.toCardioKind()
        if ct == .boxing {
            // Cladiron Watch v4 screen 139–141: Boxing skips the mode/protocol
            // picker and opens its dedicated round timer setup directly.
            WatchBoxingSetupScreen { plan in
                activeIntervalSession = ActiveIntervalSession(
                    plan: plan, kind: ct.displayName, type: .boxing)
            }
        } else {
            WatchCardioSetupView(kind: kind, location: $cardioLocation,
                                 lapLength: $cardioLapLength,
                                 unit: watchAppSettings.unit) { spec in
                if spec.trainingMode == .intervals {
                    let plan = IntervalProtocolCatalog.option(id: spec.intervalProtocolID).plan
                    activeIntervalSession = ActiveIntervalSession(
                        plan: plan, kind: ct.displayName, type: ct, spec: spec)
                } else {
                    startConfiguredCardio(ct, spec: spec)
                }
            }
        }
    }

    func startConfiguredCardio(_ type: CardioType, spec: WorkoutConfigurationSpec,
                               scheduledOccurrence: WatchScheduledOccurrenceProvenance? = nil) {
        let owns = watchManager.beginCardioWorkout(
            type: type.rawValue, spec: spec, scheduledOccurrence: scheduledOccurrence)
        guard type != .swim || owns else {
            cardioStartError = String(localized: "Another workout is already using the watch. Finish it before starting a swim so automatic distance and lap tracking can start.")
            return
        }
        activeCardioKind = spec.kind
        activeCardioSpec = spec
    }
    /// Quick Cardio launch from Today: return the existing recovery copy when
    /// another workout already owns the watch instead of starting a second one.
    func startQuickCardioFromHome() -> String? {
        guard !watchManager.isActive, !watchManager.isPhoneOwnedWorkoutActive else {
            return String(localized: "Finish your current workout first.")
        }
        startConfiguredCardio(.other, spec: WorkoutConfigurationSpec(for: "other"))
        guard activeCardioKind != nil else {
            return cardioStartError ?? String(localized: "Finish your current workout first.")
        }
        return nil
    }
}
