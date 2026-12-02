import CadenceFeatures
import Foundation
import Observation
import CadenceCore
import CadenceWorkoutFeatures

/// Memo wrapper for `SessionRenderModel.build`. On `refresh(signature:build:)`,
/// if the signature matches the last one, the rebuild is skipped. `rebuildCount`
/// is incremented only when the signature changes — a testable performance proof.
@Observable
public final class SessionHistoryCache {
    public var state = SessionRenderModel.State(contexts: [], prSetIDs: [])
    public private(set) var rebuildCount = 0
    private var lastSignature: SessionRenderModel.Signature?

    public init() {}

    /// Whether a rebuild is needed without running the build itself. The view
    /// uses this to decide whether to launch the background render build.
    public func needsRefresh(signature: SessionRenderModel.Signature) -> Bool {
        lastSignature != signature
    }

    /// Applies a State built off the main actor. Call on the main actor.
    public func apply(signature: SessionRenderModel.Signature,
                      state: SessionRenderModel.State) {
        guard needsRefresh(signature: signature) else { return }
        rebuildCount += 1
        lastSignature = signature
        self.state = state
    }

    /// Recomputes `state` only when `signature` differs from the prior call.
    /// `build` is a closure so the caller can capture a `ModelContext` without
    /// storing it on the cache.
    public func refresh(signature: SessionRenderModel.Signature,
                        build: () -> SessionRenderModel.State) {
        guard needsRefresh(signature: signature) else { return }
        apply(signature: signature, state: build())
    }
}
