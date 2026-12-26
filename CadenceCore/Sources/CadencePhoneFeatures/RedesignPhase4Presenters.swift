import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import Foundation

// MARK: - Cardio start (SPEC §4.8)

public struct RedesignCardioActivity: Equatable, Sendable, Identifiable {
    public enum Kind: Equatable, Sendable {
        case cardio(CardioType)
        case custom
    }

    public let id: String
    public let title: String
    public let symbol: String
    public let kind: Kind

    public init(id: String, title: String, symbol: String, kind: Kind) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.kind = kind
    }
}

public struct RedesignCardioStartHero: Equatable, Sendable {
    public let title: String
    public let detail: String?
    public let rationale: String?

    public init(title: String, detail: String?, rationale: String?) {
        self.title = title
        self.detail = detail
        self.rationale = rationale
    }
}

public enum RedesignCardioStartPresenter {
    /// All activities in the mockup's exact order and labels. The labels are
    /// presentation only; the underlying CardioType values are unchanged.
    public static let activities: [RedesignCardioActivity] = [
        RedesignCardioActivity(id: "run", title: "Run", symbol: "figure.run",
                               kind: .cardio(.run)),
        RedesignCardioActivity(id: "walk", title: "Walk", symbol: "figure.walk",
                               kind: .cardio(.walk)),
        RedesignCardioActivity(id: "cycle", title: "Cycle", symbol: "figure.outdoor.cycle",
                               kind: .cardio(.cycle)),
        RedesignCardioActivity(id: "swim", title: "Swim", symbol: "figure.pool.swim",
                               kind: .cardio(.swim)),
        RedesignCardioActivity(id: "rowing", title: "Rowing", symbol: "figure.rower",
                               kind: .cardio(.rowing)),
        RedesignCardioActivity(id: "elliptical", title: "Elliptical", symbol: "figure.elliptical",
                               kind: .cardio(.elliptical)),
        RedesignCardioActivity(id: "stairClimber", title: "Stair Climber", symbol: "figure.stairs",
                               kind: .cardio(.stairClimber)),
        RedesignCardioActivity(id: "dance", title: "Dance", symbol: "figure.dance",
                               kind: .cardio(.dance)),
        RedesignCardioActivity(id: "other", title: "Other", symbol: "figure.mixed.cardio",
                               kind: .cardio(.other)),
        RedesignCardioActivity(id: "custom", title: "Custom activity", symbol: "plus.circle",
                               kind: .custom)
    ]

    public static func activityTitle(for type: CardioType) -> String {
        switch type {
        case .stairClimber:
            return String(localized: "Stair Climber", bundle: FeatureLocalization.bundle)
        case .other:
            return String(localized: "Other", bundle: FeatureLocalization.bundle)
        default:
            return type.displayName
        }
    }

    public static func activityValue(type: CardioType, indoor: Bool) -> String {
        let title = activityTitle(for: type)
        guard type.usesGPS else { return title }
        let place = indoor
            ? String(localized: "Indoor", bundle: FeatureLocalization.bundle)
            : String(localized: "Outdoor", bundle: FeatureLocalization.bundle)
        return "\(title) · \(place)"
    }

    public static func phaseValue(enabled: Bool, minutes: Int) -> String {
        guard enabled else {
            return String(localized: "Off", bundle: FeatureLocalization.bundle)
        }
        return "\(max(1, minutes)) min"
    }

    public static func goalValue(meters: Double?) -> String {
        guard let meters else {
            return String(localized: "None", bundle: FeatureLocalization.bundle)
        }
        return Format.distance(meters)
    }

    public static func hero(type: CardioType,
                            suggestion: CardioSuggestion?) -> RedesignCardioStartHero {
        guard let suggestion else {
            return hero(type: type, suggestion: nil, suggestedMinutes: nil)
        }
        let title: String
        if suggestion.intensity == .interval {
            title = suggestion.protocolName
                ?? String(localized: "Intervals", bundle: FeatureLocalization.bundle)
        } else {
            title = "\(suggestion.intensity.displayName) \(activityTitle(for: type).lowercased())"
        }
        let rationale = suggestion.rationale
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return RedesignCardioStartHero(
            title: title,
            detail: "\(suggestion.durationMinutes) min · \(suggestion.intensity.displayName)",
            rationale: rationale.isEmpty ? nil : rationale)
    }

    public static func hero(type: CardioType,
                            suggestion: CardioSuggestion?,
                            suggestedMinutes: Int?) -> RedesignCardioStartHero {
        if suggestion != nil {
            return hero(type: type, suggestion: suggestion)
        }
        let minutes = suggestedMinutes.map { max(1, $0) }
        return RedesignCardioStartHero(
            title: activityTitle(for: type),
            detail: minutes.map { "\($0) min" },
            rationale: nil)
    }

    /// Maps an expanded interval plan back to its catalog preset id. Boxing
    /// and Custom plans have no catalog id and stay nil.
    public static func catalogIntervalID(for plan: IntervalPlan) -> String? {
        IntervalProtocolCatalog.all.first { option in
            option.plan == plan || option.plan.name == plan.name
        }?.id
    }
}

// MARK: - Cardio live + summary (SPEC §4.8)

public struct RedesignCardioMetric: Equatable, Sendable, Identifiable {
    public let kind: CardioLiveMetricKind
    public let title: String
    public let value: String
    public let unit: String?

    public var id: String { kind.id }

    public init(kind: CardioLiveMetricKind, title: String, value: String, unit: String?) {
        self.kind = kind
        self.title = title
        self.value = value
        self.unit = unit
    }
}

public enum RedesignCardioLivePresenter {
    /// Mockup copy for the automatic-pause banner (existing auto-pause policy
    /// and coordinator stay untouched).
    public static let autoPausedMessage =
        String(localized: "Paused automatically. No movement detected.",
               bundle: FeatureLocalization.bundle)

    private static let displayOrder: [CardioLiveMetricKind] = [
        .elapsed, .distance, .pace, .speed, .split, .pulse
    ]

    public static func metrics(type: CardioType,
                               indoor: Bool,
                               elapsed: TimeInterval,
                               distanceMeters: Double?,
                               paceSecPerKm: Double?,
                               speedMetersPerSecond: Double?,
                               heartRateBPM: Double?,
                               splitSecPer500m: Double?) -> [RedesignCardioMetric] {
        let base = CardioLiveMetricPresenter.metrics(
            type: type, indoor: indoor, elapsed: elapsed,
            distanceMeters: distanceMeters, paceSecPerKm: paceSecPerKm,
            speedMetersPerSecond: speedMetersPerSecond,
            heartRateBPM: heartRateBPM, splitSecPer500m: splitSecPer500m)
        return metrics(from: base)
    }

    public static func metrics(from base: [CardioLiveMetric]) -> [RedesignCardioMetric] {
        let indexed = base.enumerated().map { (index: $0.offset, metric: $0.element) }
        let ordered = indexed.sorted { lhs, rhs in
            let l = displayOrder.firstIndex(of: lhs.metric.kind) ?? displayOrder.count
            let r = displayOrder.firstIndex(of: rhs.metric.kind) ?? displayOrder.count
            if l != r { return l < r }
            return lhs.index < rhs.index
        }
        return ordered.map { entry in
            let metric = entry.metric
            let split = splitValue(metric.value)
            return RedesignCardioMetric(
                kind: metric.kind,
                title: title(for: metric.kind),
                value: split.value,
                unit: split.unit)
        }
    }

    /// Titles match the live mockup: TIME / DISTANCE / PACE / HEART RATE.
    public static func title(for kind: CardioLiveMetricKind) -> String {
        switch kind {
        case .elapsed: return String(localized: "Time", bundle: FeatureLocalization.bundle)
        case .distance: return String(localized: "Distance", bundle: FeatureLocalization.bundle)
        case .pace: return String(localized: "Pace", bundle: FeatureLocalization.bundle)
        case .pulse: return String(localized: "Heart rate", bundle: FeatureLocalization.bundle)
        case .speed: return String(localized: "Speed", bundle: FeatureLocalization.bundle)
        case .split: return String(localized: "Split", bundle: FeatureLocalization.bundle)
        }
    }

    public static func splitValue(_ raw: String) -> (value: String, unit: String?) {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard let space = trimmed.lastIndex(of: " ") else { return (trimmed, nil) }
        let value = String(trimmed[..<space])
        let unit = String(trimmed[trimmed.index(after: space)...])
        guard !value.isEmpty, !unit.isEmpty else { return (trimmed, nil) }
        return (value, unit)
    }
}

public struct RedesignCardioSummaryMetric: Equatable, Sendable {
    public let title: String
    public let value: String
    public let tintRole: CardioSummaryTintRole

    public init(title: String, value: String, tintRole: CardioSummaryTintRole) {
        self.title = title
        self.value = value
        self.tintRole = tintRole
    }
}

public enum CardioSummaryTintRole: Equatable, Sendable {
    case time, distance, pace, heartRate, primary
}

public struct RedesignCardioSummaryRow: Equatable, Sendable, Identifiable {
    public enum RowID: Equatable, Sendable, Hashable {
        case activity, heartRate, route, warmCool, laps, intervals, intensity
    }

    public let id: RowID
    public let title: String
    public let value: String?

    public init(id: RowID, title: String, value: String?) {
        self.id = id
        self.title = title
        self.value = value
    }
}

public struct RedesignCardioSummaryDisplay: Equatable, Sendable {
    public let completionTitle: String
    public let subtitle: String?
    public let metrics: [RedesignCardioSummaryMetric]
    public let rows: [RedesignCardioSummaryRow]
}

public enum RedesignCardioSummaryPresenter {
    public static func make(data: WorkoutSummaryData,
                            unit: DistanceUnitPreference = DistanceFormat.storedUnit()) -> RedesignCardioSummaryDisplay {
        let title = String(format: String(localized: "%@ complete",
                                          bundle: FeatureLocalization.bundle),
                           data.title)
        var metrics: [RedesignCardioSummaryMetric] = [
            .init(title: "TIME", value: Format.duration(data.durationSec), tintRole: .time)
        ]
        if let laps = data.laps {
            let value = data.targetLaps.map { "\(laps)/\($0)" } ?? "\(laps)"
            metrics.append(.init(title: "LAPS", value: value, tintRole: .pace))
        } else if let distance = data.distanceM {
            metrics.append(.init(title: "DISTANCE", value: Format.distance(distance, unit: unit),
                                 tintRole: .distance))
            metrics.append(.init(title: data.cardioType == .cycle ? "AVG SPEED" : "AVG PACE",
                                 value: DistanceFormat.rate(secPerKm: data.paceSecPerKm,
                                                            type: data.cardioType ?? .other, unit: unit,
                                                            poolLengthMeters: data.poolLengthMeters),
                                 tintRole: .pace))
        } else {
            metrics.append(.init(title: "DISTANCE", value: "—", tintRole: .distance))
        }
        metrics.append(.init(title: "AVG HEART RATE",
                             value: data.avgHR.map { String(Int($0.rounded())) } ?? "—",
                             tintRole: .heartRate))

        var rows: [RedesignCardioSummaryRow] = []
        if data.workoutID != nil, data.distanceM != nil {
            rows.append(.init(id: .activity,
                              title: String(localized: "Splits, laps and sharing", bundle: FeatureLocalization.bundle),
                              value: nil))
        }
        rows.append(contentsOf: [
            .init(id: .heartRate,
                  title: String(localized: "Heart rate", bundle: FeatureLocalization.bundle),
                  value: data.maxHR.map { "Max \(Int($0.rounded()))" } ?? "—")
        ])
        if data.route.count > 1 {
            rows.append(.init(id: .route,
                              title: String(localized: "Route", bundle: FeatureLocalization.bundle),
                              value: nil))
        }
        let warmup = data.interval?.warmupSeconds ?? data.warmupSec
        let cooldown = data.interval?.cooldownSeconds ?? data.cooldownSec
        if warmup > 0 || cooldown > 0 {
            let warmMin = Int((warmup / 60).rounded())
            let coolMin = Int((cooldown / 60).rounded())
            rows.append(.init(
                id: .warmCool,
                title: String(localized: "Warm-up and cool-down",
                              bundle: FeatureLocalization.bundle),
                value: "\(warmMin) + \(coolMin) min"))
        }
        if let laps = data.laps {
            let value = data.targetLaps.map { "\(laps)/\($0)" } ?? "\(laps)"
            rows.append(.init(id: .laps,
                              title: String(localized: "Laps", bundle: FeatureLocalization.bundle),
                              value: value))
        }
        if let interval = data.interval {
            rows.append(.init(
                id: .intervals,
                title: String(localized: "Intervals", bundle: FeatureLocalization.bundle),
                value: interval.protocolName))
        }
        if data.cardioIntensity != nil {
            rows.append(.init(
                id: .intensity,
                title: String(localized: "Intensity", bundle: FeatureLocalization.bundle),
                value: nil))
        }
        return RedesignCardioSummaryDisplay(
            completionTitle: title,
            subtitle: data.title.isEmpty ? nil : data.title,
            metrics: metrics,
            rows: rows)
    }
}

// MARK: - Intervals + Boxing (SPEC §4.8)

public struct RedesignIntervalRow: Equatable, Sendable, Identifiable {
    public enum Kind: Equatable, Sendable, Hashable {
        case preset(String)
        case boxing
        case custom
    }

    public let id: Kind
    public let title: String
    public let subtitle: String
    public let symbol: String

    public init(id: Kind, title: String, subtitle: String, symbol: String) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
    }
}

public struct RedesignBoxingRow: Equatable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let value: String

    public init(id: String, title: String, value: String) {
        self.id = id
        self.title = title
        self.value = value
    }
}

public enum RedesignIntervalsPresenter {
    private static let protocolOrder = [
        "tabata", "norwegian4x4", "gibala", "sit",
        "rehit", "tenTwentyThirty", "gillen"
    ]

    public static var protocolRows: [RedesignIntervalRow] {
        let presets = protocolOrder.compactMap { id -> RedesignIntervalRow? in
            guard let option = IntervalProtocolCatalog.all.first(where: { $0.id == id }) else {
                return nil
            }
            return RedesignIntervalRow(
                id: .preset(option.id), title: option.title,
                subtitle: option.subtitle, symbol: "timer")
        }
        let defaults = BoxingIntervalPolicy.phoneDefaults
        let boxingPlan = BoxingIntervalPolicy.plan(
            rounds: defaults.rounds, workSeconds: defaults.workSeconds,
            restSeconds: defaults.restSeconds, warmupMinutes: 0, cooldownMinutes: 0)
        let boxingMinutes = max(1, Int((boxingPlan.totalDuration / 60).rounded()))
        let boxing = RedesignIntervalRow(
            id: .boxing,
            title: String(localized: "Boxing", bundle: FeatureLocalization.bundle),
            subtitle: "\(defaults.rounds) × \(durationText(defaults.workSeconds)) / \(durationText(defaults.restSeconds)) · ~ \(boxingMinutes) min",
            symbol: "figure.boxing")
        let custom = RedesignIntervalRow(
            id: .custom,
            title: String(localized: "Custom", bundle: FeatureLocalization.bundle),
            subtitle: String(localized: "Rounds, work, rest",
                             bundle: FeatureLocalization.bundle),
            symbol: "slider.horizontal.3")
        return presets + [boxing, custom]
    }

    public static func boxingRows(rounds: Int, workSeconds: Int, restSeconds: Int,
                                  warmupMinutes: Int, cooldownMinutes: Int)
        -> [RedesignBoxingRow] {
        [
            .init(id: "rounds",
                  title: String(localized: "Rounds", bundle: FeatureLocalization.bundle),
                  value: "\(rounds)"),
            .init(id: "round",
                  title: String(localized: "Round", bundle: FeatureLocalization.bundle),
                  value: durationText(workSeconds)),
            .init(id: "rest",
                  title: String(localized: "Rest", bundle: FeatureLocalization.bundle),
                  value: durationText(restSeconds)),
            .init(id: "warmup",
                  title: String(localized: "Warm-up", bundle: FeatureLocalization.bundle),
                  value: "\(warmupMinutes) min"),
            .init(id: "cooldown",
                  title: String(localized: "Cool-down", bundle: FeatureLocalization.bundle),
                  value: "\(cooldownMinutes) min")
        ]
    }

    private static func durationText(_ seconds: Int) -> String {
        if seconds >= 60, seconds % 60 == 0 {
            return "\(seconds / 60) min"
        }
        return "\(seconds) s"
    }
}

// MARK: - HR Connect (SPEC §4.9)

public enum RedesignHRConnectPresenter {
    public static func appleWatchStatus(available: Bool, bpm: Int?,
                                        connecting: Bool = false) -> String {
        guard available else {
            return String(localized: "Unavailable", bundle: FeatureLocalization.bundle)
        }
        if bpm != nil {
            return String(localized: "Live", bundle: FeatureLocalization.bundle)
        }
        if connecting {
            return String(localized: "Connecting…", bundle: FeatureLocalization.bundle)
        }
        return String(localized: "Connect", bundle: FeatureLocalization.bundle)
    }

    public static func chestStrapStatus(connected: Bool) -> String {
        connected
            ? String(localized: "Connected", bundle: FeatureLocalization.bundle)
            : String(localized: "Connect", bundle: FeatureLocalization.bundle)
    }

    public static func showsEstimate(watchBPM: Int?, strapConnected: Bool,
                                     allowsEstimate: Bool) -> Bool {
        allowsEstimate && watchBPM == nil && !strapConnected
    }
}

// MARK: - Yoga (SPEC §4.12)

public struct RedesignYogaPoseDisplay: Equatable, Sendable {
    public let name: String
    public let sideLabel: String?
    public let remainingText: String
    public let nextPoseName: String?
    public let progress: Double
    public let isPaused: Bool

    public init(name: String, sideLabel: String?, remainingText: String,
                nextPoseName: String?, progress: Double, isPaused: Bool) {
        self.name = name
        self.sideLabel = sideLabel
        self.remainingText = remainingText
        self.nextPoseName = nextPoseName
        self.progress = progress
        self.isPaused = isPaused
    }
}

public struct RedesignYogaSummaryMetric: Equatable, Sendable {
    public let title: String
    public let value: String

    public init(title: String, value: String) {
        self.title = title
        self.value = value
    }
}

public struct RedesignYogaSummaryRow: Equatable, Sendable, Identifiable {
    public enum RowID: Equatable, Sendable, Hashable { case poses, planned }

    public let id: RowID
    public let title: String
    public let value: String

    public init(id: RowID, title: String, value: String) {
        self.id = id
        self.title = title
        self.value = value
    }
}

public struct RedesignYogaSummaryDisplay: Equatable, Sendable {
    public let title: String
    public let routineTitle: String
    public let metrics: [RedesignYogaSummaryMetric]
    public let rows: [RedesignYogaSummaryRow]
}

public enum RedesignYogaPresenter {
    public static func sideLabel(_ side: String) -> String? {
        let normalized = side.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch normalized {
        case "", "none":
            return nil
        case "right":
            return String(localized: "Right side", bundle: FeatureLocalization.bundle)
        case "left":
            return String(localized: "Left side", bundle: FeatureLocalization.bundle)
        case "both":
            return String(localized: "Both sides", bundle: FeatureLocalization.bundle)
        default:
            return "\(side.capitalized) side"
        }
    }

    public static func poseDisplay(step: YogaRoutinePlan.Step?,
                                   remainingSeconds: Int,
                                   nextStep: YogaRoutinePlan.Step?,
                                   progress: Double,
                                   isPaused: Bool,
                                   locale: Locale) -> RedesignYogaPoseDisplay {
        let remaining = max(0, remainingSeconds)
        return RedesignYogaPoseDisplay(
            name: step?.pose.text(for: locale.identifier).name ?? "",
            sideLabel: step.flatMap { sideLabel($0.side) },
            remainingText: timeText(remaining),
            nextPoseName: nextStep?.pose.text(for: locale.identifier).name,
            progress: min(1, max(0, progress)),
            isPaused: isPaused)
    }

    public static func summary(plan: YogaRoutinePlan,
                               practiceSeconds: Int,
                               completedSteps: Int) -> RedesignYogaSummaryDisplay {
        summary(routineTitle: plan.title, practiceSeconds: practiceSeconds, completedSteps: completedSteps,
                totalSteps: plan.steps.count, plannedMinutes: plan.durationMinutes)
    }

    /// The same summary for a finished session opened again later. Reads only
    /// what was saved, so it works even if the routine has since been removed.
    public static func summary(session: MindfulnessSession) -> RedesignYogaSummaryDisplay {
        let saved = session.routineTitle ?? ""
        return summary(
            routineTitle: saved.isEmpty ? String(localized: "Yoga", bundle: FeatureLocalization.bundle) : saved,
            practiceSeconds: Int(session.practiceSeconds.rounded()),
            completedSteps: session.completedSteps, totalSteps: session.totalSteps,
            plannedMinutes: max(1, Int((Double(session.plannedDurationSeconds) / 60).rounded(.up))))
    }

    /// The saved session's routine, if it is still in the library.
    public static func plan(for session: MindfulnessSession, catalog: YogaCatalog, locale: String?,
                            custom: [YogaRoutinePlan]) -> YogaRoutinePlan? {
        guard let id = session.routineID else { return nil }
        return custom.first { $0.id == id }
            ?? YogaRoutinePlanBuilder.plans(catalog: catalog, locale: locale).first { $0.id == id }
    }

    private static func summary(routineTitle: String, practiceSeconds: Int, completedSteps: Int,
                                totalSteps: Int, plannedMinutes: Int) -> RedesignYogaSummaryDisplay {
        let completed = max(0, completedSteps)
        return RedesignYogaSummaryDisplay(
            title: String(localized: "Flow complete", bundle: FeatureLocalization.bundle),
            routineTitle: routineTitle,
            metrics: [
                .init(title: "TIME", value: timeText(max(0, practiceSeconds))),
                .init(title: "POSES", value: "\(completed)")
            ],
            rows: [
                .init(id: .poses,
                      title: String(localized: "Poses", bundle: FeatureLocalization.bundle),
                      value: "\(completed)/\(totalSteps)"),
                .init(id: .planned,
                      title: String(localized: "Planned", bundle: FeatureLocalization.bundle),
                      value: "\(plannedMinutes) min")
            ])
    }

    public static func featuredPlan(plans: [YogaRoutinePlan],
                                    scheduledTitle: String?) -> YogaRoutinePlan? {
        if let scheduledTitle {
            let trimmed = scheduledTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            if let match = plans.first(where: {
                $0.title.localizedCaseInsensitiveCompare(trimmed) == .orderedSame
            }) {
                return match
            }
        }
        return plans.first
    }

    public static func timeText(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
