import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Generates today's personalized cardio locally from the phone-built 12-week
/// mirror. Starting remains an explicit action.
struct WatchCardioSuggestReviewView: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @State private var suggestion: CardioSuggestion?
    @State private var finished = false
    @State private var needsSync = false
    let onStart: (CardioSuggestion) -> Void

    var body: some View {
        ScrollView {
            Group {
                if let suggestion {
                    VStack(alignment: .leading, spacing: 8) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(suggestion.protocolName ?? suggestion.type.displayName)
                                .font(WatchType.bodyBold)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("\(suggestion.durationMinutes) min · \(suggestion.intensity.displayName)")
                                .font(WatchType.bodySemibold)
                                .fixedSize(horizontal: false, vertical: true)
                            if let observation = suggestion.observation {
                                Text(observation)
                                    .font(WatchType.body)
                                    .foregroundStyle(WatchTone.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if !suggestion.rationale.isEmpty {
                                WatchCoachLineView(line: WatchCoachLine(
                                    text: suggestion.rationale,
                                    citationIDs: suggestion.citationIDs))
                            } else if !suggestion.citationIDs.isEmpty {
                                WatchCoachLineView(line: WatchCoachLine(
                                    text: "Workout sources",
                                    citationIDs: suggestion.citationIDs))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("watchCardio.suggest.ready")
                        if watchManager.isActive {
                            Text("Finish your current workout first.")
                                .font(WatchType.caption)
                                .foregroundStyle(WatchTone.attention)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Button {
                            WatchHaptics.success()
                            onStart(suggestion)
                        } label: {
                            Label("Start", systemImage: "play.fill")
                        }
                        .buttonStyle(WatchPillStyle(kind: .primary))
                        .disabled(watchManager.isActive)
                        .accessibilityIdentifier("watchCardio.suggest.start")
                        .accessibilityHint("Starts the locally generated cardio workout")
                    }
                } else if finished && needsSync {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Sync with iPhone", systemImage: "exclamationmark.arrow.triangle.2.circlepath")
                            .font(WatchType.bodySemibold)
                        Text("Open Cladiron on your iPhone once to send your 12-week training history.")
                            .font(WatchType.body)
                            .foregroundStyle(WatchTone.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("watchCardio.suggest.needsSync")
                } else if finished {
                    Text("No personalized cardio workout is available right now.")
                        .font(WatchType.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("watchCardio.suggest.unavailable")
                } else {
                    ProgressView("Preparing personalized cardio…")
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("Personalized")
        .task(id: watchManager.mesocycleMirrorRevision) {
            await generate()
        }
    }

    @MainActor
    private func generate() async {
        suggestion = nil
        needsSync = false
        finished = false
        // Mirror decode is file I/O + plist decoding; keep it off the main actor.
        let envelope = await Task.detached(priority: .userInitiated) {
            WatchMesocycleMirrorStore().load()
        }.value
        guard !Task.isCancelled else { return }
        guard let envelope else {
            needsSync = true
            finished = true
            return
        }
        let mirror = envelope.mirror
        let result = await Task.detached(priority: .userInitiated) {
            WatchMesocycleInputBuilder.cardioSuggestion(from: mirror, now: mirror.generatedAt)
        }.value
        guard !Task.isCancelled else { return }
        suggestion = result
        finished = true
    }
}
