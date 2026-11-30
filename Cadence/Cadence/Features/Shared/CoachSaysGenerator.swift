import Foundation
import CadenceCore

#if canImport(FoundationModels)
import FoundationModels
#endif

/// The only place Cladiron talks to Apple's on-device Foundation Model. There is
/// no network fallback and no third-party provider.
enum CoachSaysGenerator {
    @MainActor
    static func text(for context: CoachSaysContext) async -> String {
        let fallback = CoachSaysComposer.sanitized(context.fallback)

        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            guard case .available = SystemLanguageModel.default.availability else {
                return fallback
            }
            do {
                let session = LanguageModelSession(instructions: """
                    You write the short "Coach says" line inside Cladiron, a private,
                    evidence-based strength and cardio app. Never provide medical advice,
                    diagnosis, treatment, or guaranteed outcomes. Never invent facts.
                    """)
                let response = try await session.respond(to: CoachSaysComposer.prompt(for: context))
                let cleaned = CoachSaysComposer.sanitized(response.content)
                return cleaned.isEmpty ? fallback : cleaned
            } catch {
                return fallback
            }
        }
        #endif
        return fallback
    }
}
