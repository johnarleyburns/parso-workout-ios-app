import Foundation
import CadenceCore

#if canImport(FoundationModels)
import FoundationModels
#endif

/// The only place Cladiron talks to Apple's on-device Foundation Model. There is
/// no network fallback and no third-party provider. Failure or timeout returns
/// nil so the UI can say the coach is unavailable instead of showing canned copy.
enum CoachSaysGenerator {
    @MainActor
    static func text(for context: CoachSaysContext) async -> String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            guard case .available = SystemLanguageModel.default.availability else {
                return nil
            }

            let generation = Task<String?, Never> { @MainActor in
                do {
                    let session = LanguageModelSession(instructions: """
                        You write the short on-device coaching message inside Cladiron,
                        a private, evidence-based strength and cardio app. You must use
                        the supplied facts exactly. Never provide medical advice,
                        diagnosis, treatment, or guaranteed outcomes. Never invent a
                        number, exercise, PR, or reason. Never label the message.
                        """)
                    let response = try await session.respond(to: CoachSaysComposer.prompt(for: context))
                    let cleaned = CoachSaysComposer.sanitized(response.content)
                    guard !cleaned.isEmpty,
                          CoachSaysComposer.isSpecific(cleaned, surface: context.surface) else { return nil }
                    return cleaned
                } catch {
                    return nil
                }
            }

            // A hard timeout that resumes the caller even if the model request
            // ignores cancellation. Without this race a stalled request leaves a
            // spinner on screen forever.
            let race = CoachSaysTimeoutRace()
            return await withCheckedContinuation { continuation in
                Task {
                    let result = await generation.value
                    await race.finish(result, continuation)
                }
                Task {
                    try? await Task.sleep(for: CoachSaysComposer.generationTimeout)
                    generation.cancel()
                    await race.finish(nil, continuation)
                }
            }
        }
        #endif
        return nil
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
