import Foundation

extension SessionView {
    /// Debug-only launch hooks used by the reproducible marketing captures.
    /// They are inert in Release and run at most once per session presentation.
    func applyScreenshotSessionRoute() {
        #if DEBUG
        guard !appliedScreenshotSessionRoute else { return }
        let arguments = ProcessInfo.processInfo.arguments
        let wantsSetEntry = arguments.contains("-CadenceScreenshotSetEntry")
        let wantsSuggestExercise = arguments.contains("-CadenceScreenshotSuggestExercise")
        guard wantsSetEntry || wantsSuggestExercise else { return }
        appliedScreenshotSessionRoute = true
        Task { @MainActor in
            // Let the workout surface finish its first layout pass before the
            // sheet presents, otherwise SwiftUI can drop the presentation.
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            if wantsSetEntry {
                let bench = session.exercisesInOrder.first {
                    $0.name.localizedCaseInsensitiveContains("Bench Press")
                } ?? exerciseForName(named: "Bench Press")
                guard let bench else { return }
                openInlineEditor(for: bench)
            } else {
                suggestExercise()
            }
        }
        #endif
    }
}
