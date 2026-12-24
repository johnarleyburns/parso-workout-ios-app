import CadenceFeatures
import Foundation

/// The source a cardio/interval/strength start will use for live heart rate.
/// The view maps this to its app-target `HRSourceChoice`.
public enum PreWorkoutHRContinue: Equatable, Sendable {
    case watch
    case bluetooth
    case none
}

/// Everything the HR gate needs to decide about the Continue/Check buttons,
/// captured as a pure value so the decision is headless-testable (field test
/// 2026-08-20 issue 6).
public struct PreWorkoutHRState: Equatable, Sendable {
    public var watchBPM: Int?
    public var strapConnected: Bool
    /// Whether "Check for Live HR" has been tapped.
    public var watchRequested: Bool
    /// The watch relay is mid-connection (`.connecting` / `.waitingForSample`).
    public var relayBusy: Bool

    public init(watchBPM: Int?,
                strapConnected: Bool,
                watchRequested: Bool,
                relayBusy: Bool) {
        self.watchBPM = watchBPM
        self.strapConnected = strapConnected
        self.watchRequested = watchRequested
        self.relayBusy = relayBusy
    }
}

/// The HR gate's Continue/Check button decisions. NFR-8: the escape hatch must
/// never be disabled by a failed or transient sensor connection, so the primary
/// action is always available and "Check for Live HR" never blocks on transient
/// relay states — a tap during a stuck relay is exactly the recovery action the
/// user wants to take.
public enum PreWorkoutHRPresenter {

    public static func continueLabel(_ s: PreWorkoutHRState) -> String {
        if s.watchBPM != nil || (s.relayBusy && !s.strapConnected) { return {
            #if os(Linux)
            "Continue with Apple Watch"
            #else
            String(localized: "Continue with Apple Watch", bundle: FeatureLocalization.bundle)
            #endif
        }() }
        if s.strapConnected { return {
            #if os(Linux)
            "Continue with Bluetooth"
            #else
            String(localized: "Continue with Bluetooth", bundle: FeatureLocalization.bundle)
            #endif
        }() }
        return {
            #if os(Linux)
            "Continue without heart rate"
            #else
            String(localized: "Continue without heart rate", bundle: FeatureLocalization.bundle)
            #endif
        }()
    }

    /// ALWAYS true — the fix. `continueAction` resolves the source for the live
    /// state, and the view stops a pending watch session before continuing
    /// without HR.
    public static func continueEnabled(_ s: PreWorkoutHRState) -> Bool {
        true
    }

    public static func continueAction(_ s: PreWorkoutHRState) -> PreWorkoutHRContinue {
        if s.watchBPM != nil { return .watch }
        if s.strapConnected { return .bluetooth }
        // A Watch that is still connecting keeps going; its readings join the
        // workout when they arrive.
        if s.relayBusy { return .watch }
        return .none
    }

    /// Whether Continue must end the Watch request. Never while it is still
    /// connecting: that closed the Watch app just as it opened.
    public static func stopsWatchOnContinue(_ s: PreWorkoutHRState) -> Bool {
        s.watchBPM == nil && !s.relayBusy
    }

    /// ALWAYS true — never blocks on `.connecting` / `.waitingForSample`. A
    /// repeat tap while connecting keeps the current request; after a timeout or
    /// failure it begins a fresh one. The visible progress state and one-minute
    /// timeout keep the connection attempt honest.
    public static func checkEnabled(_ s: PreWorkoutHRState) -> Bool {
        true
    }

    /// One-time Always-On Display tip. watchOS exposes no Always-On flag to
    /// the paired iPhone, so detection is not attempted: the tip is shown
    /// once, only after the user requests Watch HR, until dismissed.
    public static func shouldShowAlwaysOnTip(watchRequested: Bool, hasSeenTip: Bool) -> Bool {
        watchRequested && !hasSeenTip
    }
}
