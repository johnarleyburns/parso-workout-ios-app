import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Generates the personalized strength workout locally from the phone-built
/// 12-week mirror. No phone Coach snapshot is consumed here. It opens straight on
/// the workout preview, which holds the reasons and Start; no page in between.
struct WatchHomeSuggestedStrengthView: View {
    var previewLaunch: WatchLiftLaunch? = nil
    @Environment(WatchWorkoutManager.self) private var manager
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var launch: WatchLiftLaunch?
    @State private var citationIDs: [String] = []
    @State private var finished = false
    @State private var needsSync = false
    @State private var generatedRevision: String?
    @State private var isGenerating = false

    var body: some View {
        Group {
            if let launch = previewLaunch ?? launch {
                WatchStrengthPreview(launch: launch, citationIDs: citationIDs)
            } else {
                waiting
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(WatchTone.canvas.ignoresSafeArea())
                    .watchScreenTitle("Coach's Pick")
            }
        }
        .task {
            guard previewLaunch == nil else { return }
            await generateIfNeeded()
        }
        .onChange(of: manager.mesocycleMirrorRevision) { _, _ in
            Task { @MainActor in await generateIfNeeded() }
        }
    }

    /// While the workout is made, or why it can't be.
    private var waiting: some View {
        Group {
            if finished && needsSync {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Sync with iPhone").watchBodySemibold()
                        Text("Open Cladiron on your iPhone once to send your 12-week training history.")
                            .watchCaption()
                            .foregroundStyle(WatchTone.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        WatchBackButton { dismiss() }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                }
                .accessibilityIdentifier("watchStrength.personalized.needsSync")
            } else if finished {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Couldn't create your Strength workout. Try again after syncing with iPhone.")
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("watchStrength.personalized.failed")
                        WatchBackButton { dismiss() }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                }
            } else {
                ProgressView("Preparing your Strength workout…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    @MainActor
    private func generateIfNeeded() async {
        // A workout someone is already reviewing or editing is never swapped out.
        guard !isGenerating, launch == nil else { return }
        let revision = manager.mesocycleMirrorRevision
        guard WatchSuggestedStrengthRefreshPolicy.shouldGenerate(
            lastRevision: generatedRevision,
            currentRevision: revision,
            hasLaunch: launch != nil) else { return }
        generatedRevision = revision
        isGenerating = true
        defer { isGenerating = false }
        await generate()
    }

    @MainActor
    private func generate() async {
        needsSync = false
        finished = false
        // Decoding the 12-week mirror is file I/O plus a large plist decode;
        // keep it off the main actor before building the preview.
        let envelope = await Task.detached(priority: .userInitiated) {
            WatchMesocycleMirrorStore().load()
        }.value
        guard !Task.isCancelled else { return }
        guard let envelope else {
            if launch == nil {
                needsSync = true
                finished = true
            }
            return
        }
        let mirror = envelope.mirror
        let result = await Task.detached(priority: .userInitiated) {
            WatchMesocycleInputBuilder.strengthLaunch(from: mirror, now: mirror.generatedAt)
        }.value
        guard !Task.isCancelled else { return }
        generatedRevision = envelope.revision
        if let result {
            var filled = await prefilled(result.launch)
            filled.title = String(localized: "Coach's Pick")
            guard !Task.isCancelled else { return }
            launch = filled
            citationIDs = result.citationIDs
        } else if launch == nil {
            needsSync = true
        }
        finished = true
    }

    /// Fill the generated suggestion from this Watch's own history once, so the
    /// review screen shows real reps and loads and Start carries them through.
    /// The catalog and history lookups run on a background ModelContext.
    private func prefilled(_ source: WatchLiftLaunch) async -> WatchLiftLaunch {
        let container = context.container
        return await Task.detached(priority: .userInitiated) {
            let bg = ModelContext(container)
            let exercises = (try? WorkoutRepository.allExercises(bg)) ?? []
            return WatchStrengthPreviewSetup.prefilledSuggestion(source) { name in
                guard let exercise = exercises.first(where: {
                    $0.name.caseInsensitiveCompare(name) == .orderedSame
                }) else { return .empty }
                let local = WorkoutRepository.lastTimeSets(for: exercise, performedBy: nil,
                                                           excluding: nil)
                    .filter { !$0.isWarmup }
                return .init(lastSets: local.map { .init(weightKg: $0.weight, reps: $0.reps) })
            }
        }.value
    }
}
