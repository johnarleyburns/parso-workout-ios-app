import CadenceFeatures
import Foundation
import Observation
import CadenceCore

/// User preferences (REQUIREMENTS §9 decisions), persisted in UserDefaults and
/// observable for SwiftUI. Resolves the open questions with sensible defaults:
/// PR = best estimated 1RM, Epley formula, kg, 10k step goal, 90s rest, sync off.
///
/// Moved into CadenceFeatures (test-pyramid Phase 2 — the "SettingsStore" lift).
/// It already took an injected `UserDefaults`, so the persistence round-trip is
/// now headlessly testable under `swift test`. The dead `import SwiftUI` is gone;
/// nothing here uses SwiftUI (the `@Observable` macro comes from Observation).
@Observable
public final class AppSettings {
    private let defaults: DefaultsStoring

    public convenience init(defaults: UserDefaults = .standard) {
        self.init(storage: defaults)
    }

    public init(storage: DefaultsStoring) {
        let defaults = storage
        self.defaults = defaults
        // In UI-test mode, start from a clean, deterministic preference set so
        // test order can never bleed through persisted UserDefaults.
        if ProcessInfo.processInfo.arguments.contains("-uiTest") {
            for key in [SettingsKey.unit, SettingsKey.distanceUnit, SettingsKey.prRule, SettingsKey.oneRepMaxFormula,
                        SettingsKey.restSeconds, SettingsKey.warmupMinutes, SettingsKey.cooldownMinutes,
                        SettingsKey.lastHealthSync, "settings.autoRest",
                        "settings.idleTimeout", "settings.gpsHighAccuracy", "settings.autoPause",
                        "settings.intervalColorBlind", "settings.spokenCues", "settings.plateRounding",
                        "settings.showStrengthEffort", "settings.lastStrengthEffortMode",
                        "settings.preWorkoutCountdown", "settings.autoSaveHealth",
                        "settings.autoEndOnIdle", "settings.workoutSounds",
                        "settings.trainingGoal", "settings.experienceLevel",
                        "settings.preferredWorkoutStyle",
                        "settings.cardioMaximumHROverride",
                        "settings.useHRMonitoring",
                        "settings.celebrationStyle", "settings.voiceLoggingEnabled",
                        "settings.voiceConfirmationRequired", "settings.voiceLanguage",
                        "settings.smarterVoiceUnderstanding", "settings.raiseToTalk", "settings.restAlertMode",
                        "settings.hasSeenFirstSetCoachMark",
                        "settings.hasSeenAlwaysOnTip",
                        "settings.coachPreferenceProfile",
                        "settings.coachSchedulePreferences",
                        "settings.coachHidden",
                        ProgressQuestionSelection.persistenceKey,
                        ProgressStrengthSelection.persistenceKey,
                        "settings.lastTestRecommendationAt",
                        "settings.testRecommendationSnoozes",
                        "settings.excludedEquipmentIDs",
                        "settings.showSupporterBadge",
                        "settings.useWeatherForCoach"] {
                defaults.removeObject(forKey: key)
            }
        }
        self.hasSeenFirstSetCoachMark = defaults.bool(forKey: "settings.hasSeenFirstSetCoachMark")
        self.hasSeenAlwaysOnTip = defaults.bool(forKey: "settings.hasSeenAlwaysOnTip")
        self.unit = Self.read(defaults, SettingsKey.unit, MeasurementUnitPreference.self) ?? SettingsDefault.unit
        self.distanceUnit = Self.read(defaults, SettingsKey.distanceUnit, DistanceUnitPreference.self) ?? SettingsDefault.distanceUnit
        self.prRule = Self.read(defaults, SettingsKey.prRule, PRRule.self) ?? SettingsDefault.prRule
        self.formula = Self.read(defaults, SettingsKey.oneRepMaxFormula, OneRepMaxFormula.self) ?? SettingsDefault.oneRepMaxFormula
        self.restSeconds = defaults.object(forKey: SettingsKey.restSeconds) as? Int ?? SettingsDefault.restSeconds
        self.warmupMinutes = defaults.object(forKey: SettingsKey.warmupMinutes) as? Int ?? SettingsDefault.warmupMinutes
        self.cooldownMinutes = defaults.object(forKey: SettingsKey.cooldownMinutes) as? Int ?? SettingsDefault.cooldownMinutes
        self.autoStartRest = defaults.object(forKey: "settings.autoRest") as? Bool ?? true
        // Field-testing §06 polish settings.
        self.idleTimeoutMinutes = defaults.object(forKey: "settings.idleTimeout") as? Int ?? 10
        self.gpsHighAccuracy = defaults.object(forKey: "settings.gpsHighAccuracy") as? Bool ?? false
        self.autoPause = defaults.object(forKey: "settings.autoPause") as? Bool ?? true
        self.intervalColorBlind = defaults.object(forKey: "settings.intervalColorBlind") as? Bool ?? false
        self.spokenCues = defaults.object(forKey: "settings.spokenCues") as? Bool ?? false
        self.plateRounding = defaults.object(forKey: "settings.plateRounding") as? Bool ?? false
        self.showStrengthEffort = defaults.object(forKey: "settings.showStrengthEffort") as? Bool ?? false
        self.lastStrengthEffortMode = defaults.string(forKey: "settings.lastStrengthEffortMode")
            .flatMap(WatchEffortMode.init(rawValue:)) ?? .rir
        // Finished workouts write a summary to Apple Health automatically (P1 #8);
        // can be turned off in Settings.
        self.autoSaveHealth = defaults.object(forKey: "settings.autoSaveHealth") as? Bool ?? true
        // Strength idle watchdog is opt-out (batch 7 item 8); transition bells opt-out
        // (batch 7 item 9). Both default on = prior behavior.
        self.autoEndOnIdle = defaults.object(forKey: "settings.autoEndOnIdle") as? Bool ?? true
        self.workoutSounds = defaults.object(forKey: "settings.workoutSounds") as? Bool ?? true
        self.celebrationStyle = Self.read(defaults, "settings.celebrationStyle", CelebrationStyle.self) ?? .full
        self.restAlertMode = Self.read(defaults, "settings.restAlertMode", RestAlertMode.self) ?? .inAppOnly
        self.preWorkoutCountdown = defaults.object(forKey: "settings.preWorkoutCountdown") as? Int ?? 10
        // Coach engine inputs (strength-pivot P3, D4): personalize insights. Full
        // goal/experience onboarding intake comes in P7; sensible defaults until then.
        self.trainingGoal = Self.read(defaults, "settings.trainingGoal", TrainingGoal.self) ?? .hypertrophy
        self.experienceLevel = Self.read(defaults, "settings.experienceLevel", ExperienceLevel.self) ?? .intermediate
        self.preferredWorkoutStyle = Self.read(defaults, "settings.preferredWorkoutStyle", SuggestedWorkoutStyle.self) ?? .fitness
        self.userAge = defaults.object(forKey: "settings.userAge") as? Int
        self.cardioMaximumHROverride = defaults.object(forKey: "settings.cardioMaximumHROverride") as? Double
        self.syncedCardioIntensityProfile = (defaults.data(forKey: "settings.syncedCardioIntensityProfile"))
            .flatMap(CardioIntensityProfileProvider.decode)
        self.useHRMonitoring = defaults.object(forKey: "settings.useHRMonitoring") as? Bool ?? true
        self.recoveryAwareCoachV2 = defaults.object(forKey: "settings.recoveryAwareCoachV2") as? Bool ?? true
        self.lastCoachComputeDay = defaults.string(forKey: "settings.lastCoachComputeDay") ?? ""
        self.lastSeenCoachKBVersion = defaults.string(forKey: "settings.lastSeenCoachKBVersion") ?? ""
        self.coachHidden = defaults.bool(forKey: "settings.coachHidden")
        self.coachPlanOverrideWeekKey = defaults.string(forKey: "settings.coachPlanOverrideWeekKey")
        self.lastTestRecommendationAt = defaults.object(forKey: "settings.lastTestRecommendationAt") as? Date
        if let data = defaults.data(forKey: "settings.testRecommendationSnoozes"),
           let map = try? JSONDecoder().decode([String: Date].self, from: data) {
            self.testRecommendationSnoozes = map
        } else {
            self.testRecommendationSnoozes = [:]
        }
        self.favoriteRoutineIDs = Set(defaults.stringArray(forKey: "settings.favoriteRoutineIDs") ?? [])
        // Coach preferences are stored properties (not computed) so @Observable
        // tracks mutations and SwiftUI re-renders when they change.
        if let data = defaults.data(forKey: "settings.coachPreferenceProfile"),
           let profile = try? JSONDecoder().decode(CoachPreferenceProfile.self, from: data) {
            self.coachPreferenceProfile = profile
        } else {
            self.coachPreferenceProfile = .empty
        }
        if let data = defaults.data(forKey: "settings.coachSchedulePreferences"),
           let prefs = try? JSONDecoder().decode(CoachSchedulePreferences.self, from: data) {
            self.coachSchedulePreferences = prefs
        } else {
            self.coachSchedulePreferences = .default
        }
        self.lastStrengthSettings = Self.readWorkoutSettings(defaults, "settings.lastStrengthSettings")
        self.lastCardioSettings = Self.readWorkoutSettings(defaults, "settings.lastCardioSettings", fallback: .cardioDefault)
        self.excludedCardioTypeRawValues = defaults.stringArray(forKey: "settings.excludedCardioTypes") ?? []
        self.excludedHIITProtocolIDs = defaults.stringArray(forKey: "settings.excludedHIITProtocols") ?? []
        self.excludedEquipmentIDs = Set(defaults.stringArray(forKey: "settings.excludedEquipmentIDs") ?? [])
        self.showSupporterBadge = defaults.object(forKey: "settings.showSupporterBadge") as? Bool ?? true
        self.useWeatherForCoach = defaults.object(forKey: "settings.useWeatherForCoach") as? Bool ?? false
        self.lastIntervalSettings = Self.readWorkoutSettings(defaults, "settings.lastIntervalSettings", fallback: .cardioDefault)
        self.lastIntervalProtocolID = defaults.string(forKey: "settings.lastIntervalProtocolID")
        self.swimTargetLaps = defaults.object(forKey: "settings.swimTargetLaps") as? Int ?? 20
        self.lastCardioMode = Self.read(defaults, "settings.lastCardioMode", CardioTrainingMode.self) ?? .steady
        raiseOldCountdowns()
        turnOnHeartRateOnce()
        // In UI tests the countdown is off by default (so workout-start flows stay
        // fast); a test can opt in with `-preCountdown N`.
        if ProcessInfo.processInfo.arguments.contains("-uiTest") {
            let a = ProcessInfo.processInfo.arguments
            if let i = a.firstIndex(of: "-preCountdown"), i + 1 < a.count, let n = Int(a[i + 1]) {
                self.preWorkoutCountdown = n
            } else {
                self.preWorkoutCountdown = 0
            }
            // The guided warm-up is also off by default in UI tests so editor-start
            // flows land on the session fast; opt in with `-warmupMinutes N`.
            if let i = a.firstIndex(of: "-warmupMinutes"), i + 1 < a.count, let n = Int(a[i + 1]) {
                self.warmupMinutes = n
            } else {
                self.warmupMinutes = 0
            }
            if a.contains("-enableHRMonitoring") {
                self.useHRMonitoring = true
            }
            if a.contains("-coachHidden") {
                self.coachHidden = true
            }
        }
    }

    public var unit: MeasurementUnitPreference { didSet { defaults.set(unit.rawValue, forKey: SettingsKey.unit) } }
    public var distanceUnit: DistanceUnitPreference { didSet { defaults.set(distanceUnit.rawValue, forKey: SettingsKey.distanceUnit) } }
    public var prRule: PRRule { didSet { defaults.set(prRule.rawValue, forKey: SettingsKey.prRule) } }
    public var formula: OneRepMaxFormula { didSet { defaults.set(formula.rawValue, forKey: SettingsKey.oneRepMaxFormula) } }
    public var restSeconds: Int { didSet { defaults.set(restSeconds, forKey: SettingsKey.restSeconds) } }
    /// Warm-up / cool-down countdown length for strength workouts (minutes).
    public var warmupMinutes: Int { didSet { defaults.set(warmupMinutes, forKey: SettingsKey.warmupMinutes) } }
    public var cooldownMinutes: Int { didSet { defaults.set(cooldownMinutes, forKey: SettingsKey.cooldownMinutes) } }
    public var autoStartRest: Bool { didSet { defaults.set(autoStartRest, forKey: "settings.autoRest") } }
    // Field-testing §06 polish settings.
    public var idleTimeoutMinutes: Int { didSet { defaults.set(idleTimeoutMinutes, forKey: "settings.idleTimeout") } }
    public var gpsHighAccuracy: Bool { didSet { defaults.set(gpsHighAccuracy, forKey: "settings.gpsHighAccuracy") } }
    public var autoPause: Bool { didSet { defaults.set(autoPause, forKey: "settings.autoPause") } }
    public var intervalColorBlind: Bool { didSet { defaults.set(intervalColorBlind, forKey: "settings.intervalColorBlind") } }
    public var spokenCues: Bool { didSet { defaults.set(spokenCues, forKey: "settings.spokenCues") } }
    public var plateRounding: Bool { didSet { defaults.set(plateRounding, forKey: "settings.plateRounding") } }
    /// Whether the live phone/Watch strength surfaces expose the optional
    /// RPE/RIR entry controls. Off by default; toggled from workout options.
    public var showStrengthEffort: Bool { didSet { defaults.set(showStrengthEffort, forKey: "settings.showStrengthEffort") } }
    /// Last RPE/RIR scale selected by the athlete; remembered across sets and launches.
    public var lastStrengthEffortMode: WatchEffortMode {
        didSet { defaults.set(lastStrengthEffortMode.rawValue, forKey: "settings.lastStrengthEffortMode") }
    }
    /// Write a workout summary to Apple Health automatically when a workout ends.
    public var autoSaveHealth: Bool { didSet { defaults.set(autoSaveHealth, forKey: "settings.autoSaveHealth") } }
    /// Auto-end a strength workout after the idle timeout (batch 7 item 8; opt-out).
    public var autoEndOnIdle: Bool { didSet { defaults.set(autoEndOnIdle, forKey: "settings.autoEndOnIdle") } }
    /// Play a bell at workout/phase transitions (batch 7 item 9; opt-out).
    public var workoutSounds: Bool { didSet { defaults.set(workoutSounds, forKey: "settings.workoutSounds") } }
    public var celebrationStyle: CelebrationStyle { didSet { defaults.set(celebrationStyle.rawValue, forKey: "settings.celebrationStyle") } }
    public var restAlertMode: RestAlertMode { didSet { defaults.set(restAlertMode.rawValue, forKey: "settings.restAlertMode") } }
    /// Get-ready countdown before a workout starts (seconds; 0 disables).
    public var preWorkoutCountdown: Int { didSet { defaults.set(preWorkoutCountdown, forKey: "settings.preWorkoutCountdown") } }
    /// Primary training goal driving the Coach engine's insights (P3, D4).
    public var trainingGoal: TrainingGoal { didSet { defaults.set(trainingGoal.rawValue, forKey: "settings.trainingGoal") } }
    /// Training experience, scaling the engine's volume landmarks (P3).
    public var experienceLevel: ExperienceLevel { didSet { defaults.set(experienceLevel.rawValue, forKey: "settings.experienceLevel") } }
    /// Workout-family bias for Personalized suggestions. Fitness is intentionally
    /// the safe default and is only a fallback when history lacks a movement.
    public var preferredWorkoutStyle: SuggestedWorkoutStyle { didSet { defaults.set(preferredWorkoutStyle.rawValue, forKey: "settings.preferredWorkoutStyle") } }
    /// Optional user age (issue 7) for HR-zone estimation (Tanaka HRmax). nil until
    /// collected in onboarding; the HR-zone estimator defaults to 40 (US median).
    public var userAge: Int? { didSet { defaults.set(userAge, forKey: "settings.userAge") } }
    /// Optional tested/user-entered maximum HR. It outranks age prediction and is
    /// stored as a setting so new workout provenance can name its source.
    public var cardioMaximumHROverride: Double? {
        didSet { defaults.set(cardioMaximumHROverride, forKey: "settings.cardioMaximumHROverride") }
    }
    /// Watch-side persisted copy of the phone-resolved HRR profile (JSON). Never read from HealthKit.
    public var syncedCardioIntensityProfile: CardioIntensityProfile? {
        didSet {
            if let profile = syncedCardioIntensityProfile {
                defaults.set(CardioIntensityProfileProvider.encode(profile), forKey: "settings.syncedCardioIntensityProfile")
            } else {
                defaults.removeObject(forKey: "settings.syncedCardioIntensityProfile")
            }
        }
    }
    /// The synced phone profile when valid; otherwise the age / max-override fallback.
    public var resolvedCardioIntensityProfile: CardioIntensityProfile {
        if let synced = syncedCardioIntensityProfile, CardioIntensityProfileProvider.isValid(synced) { return synced }
        return CardioIntensityProfile.resolved(userEnteredMaximumHR: cardioMaximumHROverride, age: userAge)
    }
    public var useHRMonitoring: Bool { didSet { defaults.set(useHRMonitoring, forKey: "settings.useHRMonitoring") } }
    /// Recovery-aware Coach v2: new eligibility-gated decision engine. Enable by default
    /// in debug builds; can be toggled in Settings for rollback testing.
    public var recoveryAwareCoachV2: Bool { didSet { defaults.set(recoveryAwareCoachV2, forKey: "settings.recoveryAwareCoachV2") } }
    public var lastCoachComputeDay: String { didSet { defaults.set(lastCoachComputeDay, forKey: "settings.lastCoachComputeDay") } }
    /// Last Coach knowledge-base version the user has viewed in "Coach research
    /// updates" — drives the "new pack" badge when an app update bumps the KB.
    public var lastSeenCoachKBVersion: String { didSet { defaults.set(lastSeenCoachKBVersion, forKey: "settings.lastSeenCoachKBVersion") } }
    /// User opted out of coach offers on Home ("Hide Coach offers"). The coach is
    /// still reachable from the Programs tab and Settings; insights are never shown
    /// on Home in this state (coach-surface-design.md §2 `hidden`).
    public var coachHidden: Bool { didSet { defaults.set(coachHidden, forKey: "settings.coachHidden") } }
    /// The ISO week-start date string ("yyyy-MM-dd") for which the user has asked
    /// Coach to use the `.meetDeficits` constraint policy. When it matches the
    /// current week the coach plans past guardrails; when the week rolls over it
    /// auto-expires and the coach returns to safe planning. nil = safe policy.
    public var coachPlanOverrideWeekKey: String? {
        didSet { defaults.set(coachPlanOverrideWeekKey, forKey: "settings.coachPlanOverrideWeekKey") }
    }
    /// Whether the plan override is active for the current week.
    public func isPlanOverrideActive(now: Date = Date()) -> Bool {
        guard let key = coachPlanOverrideWeekKey else { return false }
        return key == Self.weekKey(for: now)
    }
    /// The ISO week-start key for the given date.
    public static func weekKey(for date: Date) -> String {
        let start = WeeklyStats.weekStart(now: date)
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: start)
    }
    /// When the coach last surfaced a fitness-test recommendation card (issue 11).
    /// Gates the card to at most once per week.
    public var lastTestRecommendationAt: Date? { didSet { defaults.set(lastTestRecommendationAt, forKey: "settings.lastTestRecommendationAt") } }
    /// Per-`AssessmentKind` snooze expiry for test recommendations ("not right now"
    /// dismissals), keyed by `AssessmentKind.rawValue`.
    public var testRecommendationSnoozes: [String: Date] {
        didSet {
            if let data = try? JSONEncoder().encode(testRecommendationSnoozes) {
                defaults.set(data, forKey: "settings.testRecommendationSnoozes")
            }
        }
    }
    /// Whether the one-time first-set teaching overlay has been dismissed.
    /// Kept in settings so it follows the user across the phone's UI state but
    /// never blocks logging or changes workout data.
    public var hasSeenFirstSetCoachMark: Bool {
        didSet { defaults.set(hasSeenFirstSetCoachMark, forKey: "settings.hasSeenFirstSetCoachMark") }
    }
    /// Whether the one-time Always-On Display tip (shown when a Watch-HR workout
    /// is requested) has been dismissed. Never shown again once set.
    public var hasSeenAlwaysOnTip: Bool {
        didSet { defaults.set(hasSeenAlwaysOnTip, forKey: "settings.hasSeenAlwaysOnTip") }
    }
    public var favoriteRoutineIDs: Set<String> { didSet { defaults.set(Array(favoriteRoutineIDs), forKey: "settings.favoriteRoutineIDs") } }

    /// Learned Coach preferences from alternative selections. Stored as JSON in
    /// UserDefaults because it is compact and gets exported transparently.
    public var coachPreferenceProfile: CoachPreferenceProfile {
        didSet {
            if let data = try? JSONEncoder().encode(coachPreferenceProfile) {
                defaults.set(data, forKey: "settings.coachPreferenceProfile")
            }
        }
    }

    /// User-selected weekly schedule preferences, replacing hard-coded defaults.
    /// Persisted as JSON in UserDefaults; defaults conservatively.
    public var coachSchedulePreferences: CoachSchedulePreferences {
        didSet {
            if let data = try? JSONEncoder().encode(coachSchedulePreferences) {
                defaults.set(data, forKey: "settings.coachSchedulePreferences")
            }
        }
    }

    public var lastStrengthSettings: WorkoutSettings {
        didSet { Self.writeWorkoutSettings(defaults, "settings.lastStrengthSettings", lastStrengthSettings) }
    }

    /// Cardio modalities the user never wants suggested (raw `CardioType` values).
    public var excludedCardioTypeRawValues: [String] {
        didSet { defaults.set(excludedCardioTypeRawValues, forKey: "settings.excludedCardioTypes") }
    }
    /// HIIT protocols (`HIITProtocol.id`) the user never wants suggested.
    public var excludedHIITProtocolIDs: [String] {
        didSet { defaults.set(excludedHIITProtocolIDs, forKey: "settings.excludedHIITProtocols") }
    }
    public func setHIITProtocolExcluded(_ id: String, _ excluded: Bool) {
        var set = Set(excludedHIITProtocolIDs)
        if excluded { set.insert(id) } else { set.remove(id) }
        excludedHIITProtocolIDs = set.sorted()
    }

    /// Canonical DB++ equipment IDs the user has unchecked. Empty means every
    /// catalog item is available — the default and the Reset state.
    public var excludedEquipmentIDs: Set<String> {
        didSet { defaults.set(excludedEquipmentIDs.sorted(), forKey: "settings.excludedEquipmentIDs") }
    }
    public var allowedEquipmentIDs: Set<String> {
        EquipmentCatalog.allIDs.subtracting(excludedEquipmentIDs)
    }
    public func isEquipmentAllowed(_ id: String) -> Bool {
        !excludedEquipmentIDs.contains(id)
    }
    public func setEquipmentAllowed(_ id: String, _ allowed: Bool) {
        if allowed { excludedEquipmentIDs.remove(id) } else { excludedEquipmentIDs.insert(id) }
    }
    public func resetEquipmentRestrictions() {
        excludedEquipmentIDs.removeAll()
    }
    public func clearEquipmentRestrictions() {
        excludedEquipmentIDs = EquipmentCatalog.allIDs
    }
    /// Whether the earned Supporter badge is shown on Today. Defaults on.
    public var showSupporterBadge: Bool {
        didSet { defaults.set(showSupporterBadge, forKey: "settings.showSupporterBadge") }
    }
    /// Explicit opt-in for local weather in recommendations. Defaults off;
    /// location authorization alone never enables a weather claim.
    public var useWeatherForCoach: Bool {
        didSet { defaults.set(useWeatherForCoach, forKey: "settings.useWeatherForCoach") }
    }
    public var excludedCardioTypes: Set<CardioType> {
        Set(excludedCardioTypeRawValues.compactMap(CardioType.init(rawValue:)))
    }
    public func setCardioTypeExcluded(_ type: CardioType, _ excluded: Bool) {
        var set = Set(excludedCardioTypeRawValues)
        if excluded { set.insert(type.rawValue) } else { set.remove(type.rawValue) }
        excludedCardioTypeRawValues = set.sorted()
    }
    public var lastCardioSettings: WorkoutSettings {
        didSet { Self.writeWorkoutSettings(defaults, "settings.lastCardioSettings", lastCardioSettings) }
    }

    public var lastIntervalSettings: WorkoutSettings {
        didSet { Self.writeWorkoutSettings(defaults, "settings.lastIntervalSettings", lastIntervalSettings) }
    }

    /// The old switch sat in Options, was off by default and decided nothing. On
    /// the start pages it is on until someone turns it off there.
    private func turnOnHeartRateOnce() {
        let key = "settings.heartRateOnStartPages"
        guard !defaults.bool(forKey: key) else { return }
        defaults.set(true, forKey: key)
        useHRMonitoring = true
    }

    /// Get Ready used to be 5 seconds, and that number stayed in every saved
    /// setting after the default became 10. Raised once; a shorter time chosen
    /// afterwards is kept, and so is "off".
    private func raiseOldCountdowns() {
        let key = "settings.countdownRaisedToTen"
        guard !defaults.bool(forKey: key) else { return }
        defaults.set(true, forKey: key)
        let ten = GetReadyCountdown.defaultSeconds
        func raised(_ old: WorkoutSettings) -> WorkoutSettings {
            guard (1..<ten).contains(old.preWorkoutCountdown) else { return old }
            var new = old
            new.preWorkoutCountdown = ten
            return new
        }
        if (1..<ten).contains(preWorkoutCountdown) { preWorkoutCountdown = ten }
        lastStrengthSettings = raised(lastStrengthSettings)
        lastCardioSettings = raised(lastCardioSettings)
        lastIntervalSettings = raised(lastIntervalSettings)
    }

    /// The pool laps aimed for last time.
    public var swimTargetLaps: Int {
        didSet { defaults.set(swimTargetLaps, forKey: "settings.swimTargetLaps") }
    }

    /// Steady state or intervals, whichever was picked last under any cardio.
    public var lastCardioMode: CardioTrainingMode {
        didSet { defaults.set(lastCardioMode.rawValue, forKey: "settings.lastCardioMode") }
    }

    /// The interval protocol last chosen under any cardio type. nil means the
    /// user has never chosen one, so the UI falls back to Tabata.
    public var lastIntervalProtocolID: String? {
        didSet {
            if let lastIntervalProtocolID {
                defaults.set(lastIntervalProtocolID, forKey: "settings.lastIntervalProtocolID")
            } else {
                defaults.removeObject(forKey: "settings.lastIntervalProtocolID")
            }
        }
    }

    private static func readWorkoutSettings(_ defaults: DefaultsStoring, _ key: String,
                                            fallback: WorkoutSettings = .default) -> WorkoutSettings {
        guard let data = defaults.data(forKey: key),
              let ws = try? JSONDecoder().decode(WorkoutSettings.self, from: data)
        else { return fallback }
        return ws
    }

    private static func writeWorkoutSettings(_ defaults: DefaultsStoring, _ key: String, _ ws: WorkoutSettings) {
        if let data = try? JSONEncoder().encode(ws) {
            defaults.set(data, forKey: key)
        }
    }

    @discardableResult
    public func recordCoachSelection(_ session: CoachSession, alternatives: [CoachSession],
                                     at date: Date = Date()) -> CoachPreferenceProfile {
        var profile = coachPreferenceProfile
        profile.recordSelection(session, from: alternatives, at: date)
        coachPreferenceProfile = profile
        return profile
    }

    public func isRoutineFavorite(_ id: String) -> Bool { favoriteRoutineIDs.contains(id) }
    public func toggleFavoriteRoutine(_ id: String) {
        if favoriteRoutineIDs.contains(id) { favoriteRoutineIDs.remove(id) }
        else { favoriteRoutineIDs.insert(id) }
    }

    private static func read<T: RawRepresentable>(_ d: DefaultsStoring, _ key: String, _ type: T.Type) -> T? where T.RawValue == String {
        guard let raw = d.string(forKey: key) else { return nil }
        return T(rawValue: raw)
    }
}

// MARK: - Lossless preferences export/import (FR-6.2)

public extension AppSettings {
    /// A complete snapshot of all preferences (settings + schedule + learned coach
    /// profile) so a fresh install round-trips exactly.
    func exportPreferences() -> ExportPreferences {
        ExportPreferences(
            unit: unit.rawValue, distanceUnit: distanceUnit.rawValue,
            prRule: prRule.rawValue, oneRepMaxFormula: formula.rawValue,
            restSeconds: restSeconds,
            warmupMinutes: warmupMinutes, cooldownMinutes: cooldownMinutes, autoStartRest: autoStartRest,
            idleTimeoutMinutes: idleTimeoutMinutes, gpsHighAccuracy: gpsHighAccuracy, autoPause: autoPause,
            intervalColorBlind: intervalColorBlind, spokenCues: spokenCues, plateRounding: plateRounding,
            autoSaveHealth: autoSaveHealth, autoEndOnIdle: autoEndOnIdle, workoutSounds: workoutSounds,
            celebrationStyle: celebrationStyle.rawValue,
            restAlertMode: restAlertMode.rawValue,
            preWorkoutCountdown: preWorkoutCountdown, trainingGoal: trainingGoal.rawValue,
            experienceLevel: experienceLevel.rawValue, preferredWorkoutStyle: preferredWorkoutStyle.rawValue,
            useHRMonitoring: useHRMonitoring,
            recoveryAwareCoachV2: recoveryAwareCoachV2, favoriteRoutineIDs: Array(favoriteRoutineIDs),
            schedulePreferences: coachSchedulePreferences, coachProfile: coachPreferenceProfile,
            lastTestRecommendationAt: lastTestRecommendationAt,
            testRecommendationSnoozes: testRecommendationSnoozes.isEmpty ? nil : testRecommendationSnoozes,
            userAge: userAge, cardioMaximumHROverride: cardioMaximumHROverride,
            excludedEquipmentIDs: excludedEquipmentIDs.sorted(),
            showSupporterBadge: showSupporterBadge, activity: ActivityPreferences.load(defaults))
    }

    /// Restores preferences from an imported export. Only non-nil fields are applied
    /// (partial/legacy exports never clobber existing settings).
    func applyImportedPreferences(_ p: ExportPreferences) {
        if let v = p.unit.flatMap(MeasurementUnitPreference.init(rawValue:)) { unit = v }
        if let v = p.distanceUnit.flatMap(DistanceUnitPreference.init(rawValue:)) { distanceUnit = v }
        if let v = p.prRule.flatMap(PRRule.init(rawValue:)) { prRule = v }
        if let v = p.oneRepMaxFormula.flatMap(OneRepMaxFormula.init(rawValue:)) { formula = v }
        if let v = p.restSeconds { restSeconds = v }
        if let v = p.warmupMinutes { warmupMinutes = v }
        if let v = p.cooldownMinutes { cooldownMinutes = v }
        if let v = p.autoStartRest { autoStartRest = v }
        if let v = p.idleTimeoutMinutes { idleTimeoutMinutes = v }
        if let v = p.gpsHighAccuracy { gpsHighAccuracy = v }
        if let v = p.autoPause { autoPause = v }
        if let v = p.intervalColorBlind { intervalColorBlind = v }
        if let v = p.spokenCues { spokenCues = v }
        if let v = p.plateRounding { plateRounding = v }
        if let v = p.autoSaveHealth { autoSaveHealth = v }
        if let v = p.autoEndOnIdle { autoEndOnIdle = v }
        if let v = p.workoutSounds { workoutSounds = v }
        if let v = p.celebrationStyle.flatMap(CelebrationStyle.init(rawValue:)) { celebrationStyle = v }
        if let v = p.restAlertMode.flatMap(RestAlertMode.init(rawValue:)) { restAlertMode = v }
        if let v = p.preWorkoutCountdown { preWorkoutCountdown = v }
        if let v = p.trainingGoal.flatMap(TrainingGoal.init(rawValue:)) { trainingGoal = v }
        if let v = p.experienceLevel.flatMap(ExperienceLevel.init(rawValue:)) { experienceLevel = v }
        if let v = p.preferredWorkoutStyle.flatMap(SuggestedWorkoutStyle.init(rawValue:)) { preferredWorkoutStyle = v }
        if let v = p.useHRMonitoring { useHRMonitoring = v }
        if let v = p.recoveryAwareCoachV2 { recoveryAwareCoachV2 = v }
        if let v = p.favoriteRoutineIDs { favoriteRoutineIDs = Set(v) }
        if let v = p.schedulePreferences { coachSchedulePreferences = v }
        if let v = p.coachProfile { coachPreferenceProfile = v }
        if let v = p.lastTestRecommendationAt { lastTestRecommendationAt = v }
        if let v = p.testRecommendationSnoozes { testRecommendationSnoozes = v }
        if let v = p.userAge { userAge = v }
        if let v = p.cardioMaximumHROverride { cardioMaximumHROverride = v }
        if let v = p.excludedEquipmentIDs { excludedEquipmentIDs = Set(v) }; if let v = p.showSupporterBadge { showSupporterBadge = v }
        if let v = p.activity { ActivityPreferences(defaults: defaults).apply(v) }
    }
}
