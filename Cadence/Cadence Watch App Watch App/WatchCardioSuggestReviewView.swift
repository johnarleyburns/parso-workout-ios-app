import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 097 — personalized cardio plan review before setup.
struct WatchCardioSuggestReviewView: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(\.dismiss) private var dismiss
    @State private var suggestion: CardioSuggestion?
    @State private var finished = false
    @State private var needsSync = false
    @State private var showingWhy = false
    let onStart: (CardioSuggestion) -> Void

    var body: some View {
        ScrollView {
            Group {
                if let suggestion {
                    VStack(spacing: 6) {
                        WatchTitleSubtitleCard(
                            title: planTitle(suggestion),
                            subtitle: String(localized: "\(suggestion.durationMinutes) min · \(suggestion.intensity.displayName)"))
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("watchCardio.suggest.ready")
                        Button {
                            WatchHaptics.tap()
                            showingWhy = true
                        } label: {
                            WatchTitleSubtitleCard(title: String(localized: "Why this plan"), showsChevron: true)
                        }
                        .buttonStyle(.watchTap)
                        .accessibilityIdentifier("watchCardio.suggest.why")
                        if watchManager.isActive {
                            Text("Finish your current workout first.")
                                .watchCaption()
                                .foregroundStyle(WatchTone.attention)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Button {
                            WatchHaptics.success()
                            onStart(suggestion)
                        } label: {
                            Text("Start")
                                .watchBodyBold()
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(WatchPillStyle(kind: .primary))
                        .disabled(watchManager.isActive)
                        .accessibilityIdentifier("watchCardio.suggest.start")
                    }
                } else if finished && needsSync {
                    VStack(alignment: .leading, spacing: 6) {
                        WatchTitleSubtitleCard(
                            title: String(localized: "Sync with iPhone"),
                            subtitle: String(localized: "Open Cladiron on your iPhone once to send your 12-week training history."))
                    }
                    .accessibilityIdentifier("watchCardio.suggest.needsSync")
                } else if finished {
                    Text("No personalized cardio workout is available right now.")
                        .watchBody()
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("watchCardio.suggest.unavailable")
                } else {
                    ProgressView("Preparing personalized cardio…")
                        .frame(maxWidth: .infinity)
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchCardioSuggest.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Cardio plan")
        .sheet(isPresented: $showingWhy) {
            NavigationStack {
                whySheet
            }
        }
        .task(id: watchManager.mesocycleMirrorRevision) {
            await generate()
        }
    }

    private func planTitle(_ suggestion: CardioSuggestion) -> String {
        if let protocolName = suggestion.protocolName, !protocolName.isEmpty { return protocolName }
        return suggestion.indoor ? String(localized: "Indoor \(suggestion.type.displayName)")
                                 : suggestion.type.displayName
    }

    @ViewBuilder
    private var whySheet: some View {
        if let suggestion {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    if let observation = suggestion.observation, !observation.isEmpty {
                        WatchTitleSubtitleCard(title: String(localized: "Weekly coverage"), subtitle: observation)
                    }
                    if !suggestion.rationale.isEmpty {
                        WatchTitleSubtitleCard(title: String(localized: "Why this plan"), subtitle: suggestion.rationale)
                    }
                    if !suggestion.citationIDs.isEmpty {
                        WatchCoachLineView(line: WatchCoachLine(
                            text: String(localized: "Workout sources"),
                            citationIDs: suggestion.citationIDs))
                    }
                    Button("Done") { showingWhy = false }
                        .buttonStyle(WatchPillStyle(kind: .primary))
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 6)
            }
            .background(WatchTone.canvas.ignoresSafeArea())
            .watchScreenTitle("Why this plan")
        }
    }

    @MainActor
    private func generate() async {
        suggestion = nil
        needsSync = false
        finished = false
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
