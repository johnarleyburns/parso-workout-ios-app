import Foundation
import Observation
import CadenceCore

#if canImport(FoundationModels)
import FoundationModels
#endif

/// The only place Cladiron talks to Apple's on-device Foundation Model. There is
/// no network fallback and no third-party provider. The app computes the fact;
/// the model may only reword it, and any reword that invents a number is rejected.
@MainActor
enum CoachSaysGenerator {
    /// Longer than the old 8 s so a cold model has time to answer, while still
    /// bounding the wait. It includes queue time, which is why the old generator
    /// created orphaned requests when a live view changed sets.
    static let generationTimeout = CoachSaysComposer.generationTimeout

    static func prewarm() {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            guard case .available = SystemLanguageModel.default.availability else {
                CoachSaysDiagnostics.shared.refreshAvailability()
                return
            }
            if liveSession == nil {
                liveSession = LanguageModelSession(instructions: """
                You are a concise, evidence-grounded training coach inside Cladiron.
                Use only the supplied facts. Never invent values, trends, targets, or
                causes. Never use generic motivational language or give medical advice.
                """)
            }
            liveSession?.prewarm()
            CoachSaysDiagnostics.shared.record("Preloaded on-device model")
        } else {
            CoachSaysDiagnostics.shared.refreshAvailability()
        }
        #else
        CoachSaysDiagnostics.shared.refreshAvailability()
        #endif
    }

    /// Rewrites one deterministic live insight. Never returns nil: the
    /// deterministic sentence is always a valid answer.
    static func phrase(_ insight: LiveInsight, avoiding recentLines: [String] = []) async -> String {
        let fallback = insight.text
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            guard case .available = SystemLanguageModel.default.availability else {
                CoachSaysDiagnostics.shared.refreshAvailability()
                return fallback
            }
            let recent = recentLines.suffix(3).joined(separator: " | ")
            let prompt = """
            Reword this single factual sentence for a lifter. Keep every number and unit exactly as written.
            Do not add any number, advice, praise, new fact, heading, or markdown.
            Use at most 24 words.
            \(recent.isEmpty ? "" : "Do not repeat these recent lines: \(recent)")
            Fact: \(insight.text)
            """
            let raw = await generation(prompt: prompt, reuseLiveSession: true)
            let candidate = raw.map(CoachSaysComposer.sanitized) ?? ""
            guard !candidate.isEmpty,
                  CoachTextGuard.isGrounded(candidate, against: insight.text),
                  !recentLines.contains(where: { $0.caseInsensitiveCompare(candidate) == .orderedSame })
            else {
                CoachSaysDiagnostics.shared.record("Kept deterministic live line")
                return fallback
            }
            CoachSaysDiagnostics.shared.record("Reworded live line")
            return candidate
        }
        #endif
        CoachSaysDiagnostics.shared.refreshAvailability()
        return fallback
    }

    /// The shared generator for the non-live Coach says surfaces. Returns nil
    /// only when the model is unavailable, times out, or produces a sentence
    /// that is not grounded in this screen's facts; the surfaces show an honest
    /// unavailable state rather than canned coaching copy.
    static func text(for context: CoachSaysContext) async -> String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            guard case .available = SystemLanguageModel.default.availability else {
                CoachSaysDiagnostics.shared.refreshAvailability()
                return nil
            }
            let candidate = await generation(
                prompt: CoachSaysComposer.prompt(for: context),
                reuseLiveSession: false)
            guard let cleaned = candidate.map(CoachSaysComposer.sanitized),
                  !cleaned.isEmpty,
                  CoachSaysComposer.isSpecific(cleaned,
                                               facts: context.facts,
                                               surface: context.surface)
            else {
                CoachSaysDiagnostics.shared.record("Rejected or unavailable response")
                return nil
            }
            CoachSaysDiagnostics.shared.record("Generated on-device")
            return cleaned
        }
        #endif
        CoachSaysDiagnostics.shared.refreshAvailability()
        return nil
    }

    /// Bounded race with cancellation propagation: the inner generation is
    /// cancelled when SwiftUI cancels the view's `.task(id:)`, so a changing set
    /// no longer leaves an orphaned model request queued.
    private static func generation(prompt: String,
                                   reuseLiveSession: Bool) async -> String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let work = Task<String?, Never> { @MainActor in
                do {
                    let model = (reuseLiveSession ? liveSession : nil)
                        ?? LanguageModelSession(instructions: """
                You are a concise, evidence-grounded training coach inside Cladiron.
                Use only the supplied facts. Never invent values, trends, targets, or
                causes. Never use generic motivational language or give medical advice.
                """)
                    let response = try await model.respond(to: prompt, generating: CoachLine.self)
                    return response.content.text
                } catch {
                    return nil
                }
            }
            let race = CoachSaysTimeoutRace()
            return await withTaskCancellationHandler {
                await withCheckedContinuation { continuation in
                    Task {
                        let result = await work.value
                        await race.finish(result, continuation)
                    }
                    Task {
                        try? await Task.sleep(for: generationTimeout)
                        work.cancel()
                        await race.finish(nil, continuation)
                    }
                }
            } onCancel: {
                work.cancel()
            }
        }
        #endif
        return nil
    }

    static var availabilityDescription: String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return "Available"
            case .unavailable(let reason):
                switch reason {
                case .deviceNotEligible:
                    return "Unavailable: this device does not support Apple Intelligence"
                case .appleIntelligenceNotEnabled:
                    return "Unavailable: Apple Intelligence is off"
                case .modelNotReady:
                    return "Unavailable: the on-device model is not ready"
                @unknown default:
                    return "Unavailable: \(reason)"
                }
            @unknown default:
                return "Unavailable: unknown reason"
            }
        }
        #endif
        return "Unavailable: Foundation Models is not supported on this OS"
    }

    #if canImport(FoundationModels)
    @available(iOS 26.0, *)
    @MainActor
    private static var liveSession: LanguageModelSession?
    #endif
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable
private struct CoachLine {
    @Guide(description: "One short sentence in plain text, no heading or markdown.")
    let text: String
}
#endif

/// Local-only diagnostics for Settings → Advanced → Coach. It never stores
/// workout content or identifiers, only the availability reason and the last
/// generation outcome.
@MainActor
@Observable
final class CoachSaysDiagnostics {
    static let shared = CoachSaysDiagnostics()

    private(set) var availability = "Not checked"
    private(set) var last = "No Coach says request yet."

    private init() {}

    func refreshAvailability() {
        availability = CoachSaysGenerator.availabilityDescription
    }

    func record(_ outcome: String) {
        last = outcome
        refreshAvailability()
    }
}

private actor CoachSaysTimeoutRace {
    private var finished = false

    func finish(_ value: String?,
                _ continuation: CheckedContinuation<String?, Never>) {
        guard !finished else { return }
        finished = true
        continuation.resume(returning: value)
    }
}
