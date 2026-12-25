import CadenceFeatures
import CadenceCore
import Foundation

/// How a cardio workout is structured. Every cardio modality offers both:
/// steady state (the existing continuous recorder) and intervals (the existing
/// work/rest interval runner). HIIT is no longer a workout type of its own.
public enum CardioTrainingMode: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case steady
    case intervals

    public static let defaultMode: CardioTrainingMode = .steady

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .steady: return featureText("Steady state")
        case .intervals: return featureText("Intervals")
        }
    }

    public var symbol: String {
        switch self {
        case .steady: return "waveform.path.ecg"
        case .intervals: return "square.stack.3d.up.fill"
        }
    }
}

/// One documented interval protocol offered under every cardio type. The
/// catalog is the single source for the phone picker, the Watch picker, their
/// info sheets and the last-used fallback.
public struct IntervalProtocolOption: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    /// Structure plus approximate total time, e.g. "8 × 20s / 10s · ~ 9 min".
    public let subtitle: String
    public let detail: String
    public let citationIDs: [String]
    public let plan: IntervalPlan

    public var totalMinutes: Int { max(1, Int((plan.totalDuration / 60).rounded())) }

    public init(id: String, title: String, subtitle: String, detail: String,
                citationIDs: [String], plan: IntervalPlan) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.detail = detail
        self.citationIDs = citationIDs
        self.plan = plan
    }
}

public enum IntervalProtocolCatalog {
    public static let fallbackID = "tabata"

    /// User-facing order, with Tabata first because it is the fallback.
    public static let all: [IntervalProtocolOption] = [
        IntervalProtocolOption(
            id: "tabata",
            title: "Tabata",
            subtitle: HIITProtocol.tabata.subtitle,
            detail: "Developed by Prof. Izumi Tabata for Olympic speed skaters. 20 s of all-out work alternates with 10 s of rest across 8 rounds — just 4 minutes of high-intensity intervals that improve both anaerobic capacity and VO₂max.",
            citationIDs: ["tabata1996", "hiitVo2max"],
            plan: HIITProtocol.tabata.intervalPlan),
        IntervalProtocolOption(
            id: "norwegian4x4",
            title: "Norwegian 4×4",
            subtitle: HIITProtocol.norwegian4x4.subtitle,
            detail: "Four 4-minute work intervals at ~90–95 % HRmax separated by 3-minute active recovery periods. This protocol is one of the best-researched methods for improving VO₂max in healthy adults.",
            citationIDs: ["hiitVo2max", "gillenSIT2016"],
            plan: HIITProtocol.norwegian4x4.intervalPlan),
        IntervalProtocolOption(
            id: "gibala",
            title: "Gibala",
            subtitle: HIITProtocol.gibala.subtitle,
            detail: "Named after Martin Gibala's sprint-interval research. 60 s of hard work alternates with 60 s of recovery for 8 rounds, totalling ~20 min. Produces metabolic adaptations comparable to much longer moderate-intensity training.",
            citationIDs: ["gibala2006", "hiitVo2max"],
            plan: HIITProtocol.gibala.intervalPlan),
        IntervalProtocolOption(
            id: "sit",
            title: "SIT (Wingate)",
            subtitle: HIITProtocol.sit.subtitle,
            detail: "Four 30 s all-out Wingate sprints with 4-minute passive recovery per round. Sprint-interval training (SIT) is a potent but demanding protocol — best reserved for experienced exercisers comfortable with maximal effort.",
            citationIDs: ["wingateTest", "slothSIT2013", "gillenSIT2016"],
            plan: HIITProtocol.sit.intervalPlan),
        IntervalProtocolOption(
            id: "tenTwentyThirty",
            title: "10-20-30",
            subtitle: HIITProtocol.tenTwentyThirty.subtitle,
            detail: "30 s low / 20 s moderate / 10 s sprint — 5 cycles per set across 3 sets with recovery between. This stepping pattern reduced training volume by ~50 % while improving 5 km race performance and cardiovascular health markers.",
            citationIDs: ["gunnarsson1020302012", "hiitVo2max"],
            plan: HIITProtocol.tenTwentyThirty.intervalPlan),
        IntervalProtocolOption(
            id: "rehit",
            title: "REHIT",
            subtitle: HIITProtocol.rehit.subtitle,
            detail: "Reduced-Exertion HIIT — just 2 all-out 20 s sprints in a single 10-minute session. One of the lowest time-commitment protocols shown to improve insulin sensitivity and VO₂max in previously inactive adults.",
            citationIDs: ["metcalfeREHIT2012", "hiitVo2max"],
            plan: HIITProtocol.rehit.intervalPlan),
        IntervalProtocolOption(
            id: "gillen",
            title: "Gillen",
            subtitle: HIITProtocol.gillen.subtitle,
            detail: "Stationary bicycle sprint-interval training (SIT): 2 min easy warm-up, three 20 s all-out sprints with 2 min easy recovery, then a 3 min cool-down — 10 minutes total. In a small trial of previously sedentary young men training three times a week for 12 weeks, it improved VO₂peak and cardiometabolic health similarly to moderate continuous cycling despite far less exercise time. All-out effort: opt-in, not for unprepared users, and distinct from REHIT.",
            citationIDs: ["gillenSIT2016"],
            plan: HIITProtocol.gillen.intervalPlan),
    ]

    public static func contains(id: String) -> Bool { all.contains { $0.id == id } }

    public static func option(id: String?) -> IntervalProtocolOption {
        guard let id, let option = all.first(where: { $0.id == id }) else {
            return all.first { $0.id == fallbackID }!
        }
        return option
    }

    /// The saved selection when valid; Tabata when none was used or a future /
    /// retired protocol id is found in preferences.
    public static func resolvedProtocolID(_ storedID: String?) -> String {
        guard let storedID, contains(id: storedID) else { return fallbackID }
        return storedID
    }
}

/// The interval side of a cardio setup screen. Small and value-only so the
/// phone and Watch can share the exact fallback and plan logic.
public struct CardioIntervalSelection: Equatable, Sendable {
    public private(set) var protocolID: String
    /// A Boxing or Custom interval built on the Intervals screen. Preset
    /// choices continue to resolve through `protocolID` (and persist there).
    public private(set) var customPlan: IntervalPlan?

    public init(storedID: String?) {
        protocolID = IntervalProtocolCatalog.resolvedProtocolID(storedID)
        customPlan = nil
    }

    public var option: IntervalProtocolOption { IntervalProtocolCatalog.option(id: protocolID) }
    public var plan: IntervalPlan { customPlan ?? option.plan }
    public var title: String { customPlan?.name ?? option.title }
    public var subtitle: String {
        if let customPlan {
            let minutes = max(1, Int((customPlan.totalDuration / 60).rounded()))
            return "~ \(minutes) min"
        }
        return option.subtitle
    }

    public mutating func select(_ id: String) {
        protocolID = IntervalProtocolCatalog.resolvedProtocolID(id)
        customPlan = nil
    }

    /// Selects a full interval plan. Catalog presets keep their id; Boxing
    /// and Custom plans are held as the active selection for this setup.
    public mutating func select(plan: IntervalPlan) {
        if let option = IntervalProtocolCatalog.all.first(where: {
            $0.plan == plan || $0.plan.name == plan.name
        }) {
            protocolID = option.id
            customPlan = nil
        } else {
            customPlan = plan
        }
    }
}

public extension AppSettings {
    /// Last interval protocol the user actively selected. Stored per device and
    /// mirrored to the Watch through `WatchSync.Preferences`.
    var cardioIntervalSelection: CardioIntervalSelection {
        get { CardioIntervalSelection(storedID: lastIntervalProtocolID) }
        set { lastIntervalProtocolID = newValue.protocolID }
    }
}
