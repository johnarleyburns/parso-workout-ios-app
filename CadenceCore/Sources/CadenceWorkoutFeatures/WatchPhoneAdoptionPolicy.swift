import Foundation

/// Whether a `start_workout` command from the phone may take over the workout
/// already recording on the Watch, instead of being rejected and followed by a
/// stop and a second start (which closed the workout the phone had just opened).
public enum WatchPhoneAdoptionPolicy {
    public struct State: Equatable, Sendable {
        public var isActive: Bool
        /// The phone opened the app and its command has not named the workout yet.
        public var awaitingPhoneCommand: Bool
        public var currentRequestID: String?
        public var currentType: String?
        /// A cardio workout the user started on the Watch itself.
        public var hasWatchOwnedCardio: Bool

        public init(isActive: Bool, awaitingPhoneCommand: Bool, currentRequestID: String?,
                    currentType: String?, hasWatchOwnedCardio: Bool) {
            self.isActive = isActive
            self.awaitingPhoneCommand = awaitingPhoneCommand
            self.currentRequestID = currentRequestID
            self.currentType = currentType
            self.hasWatchOwnedCardio = hasWatchOwnedCardio
        }
    }

    public static func canAdopt(_ state: State, requestedType: String) -> Bool {
        guard state.isActive, !state.hasWatchOwnedCardio else { return false }
        if state.currentRequestID == nil { return state.awaitingPhoneCommand }
        // The phone asked again for the same workout: keep recording, new name.
        return state.currentType == requestedType
    }
}
