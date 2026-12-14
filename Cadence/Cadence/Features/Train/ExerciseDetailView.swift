import SwiftUI
import SwiftData
import CadenceCore
import CadenceExerciseImages

struct ExerciseDetailView: View {
    enum ScreenshotSection: String {
        case muscles
        case instructions
    }

    let exercise: Exercise
    var actionTitle: String = "Add"
    var actionSystemImage: String = "plus"
    var onPick: ((Exercise) -> Void)?
    /// Modal pickers pop after picking; Find's read-only detail stays put.
    var dismissesAfterPick = true
    /// Debug-only anchor used by the marketing screenshot route.
    var screenshotSection: ScreenshotSection? = nil

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var appModel

    @State private var showEditSheet = false
    @State private var showExclusionSheet = false
    @Query private var exclusions: [ExerciseSuggestionExclusion]

    private var imageURLs: [URL] { ExerciseLibrary.imageURLs(forImageName: exercise.imageName) }
    private var customImages: [UIImage] {
        exercise.customPhotoData.compactMap(UIImage.init(data:))
    }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !imageURLs.isEmpty || !customImages.isEmpty {
                    imageRow
                }

                if !exercise.directMuscles.isEmpty || !exercise.indirectMuscles.isEmpty {
                    MuscleCoverageDiagram(
                        direct: Set(exercise.directMuscles),
                        indirect: Set(exercise.indirectMuscles),
                        height: 190)
                        .accessibilityIdentifier("exercise.muscleDiagram")
                }

                if exercise.isCustom {
                    customEditBanner
                }

                suggestionPreference

                facets

                if !volumeMuscles.isEmpty {
                    volumeSection.id(ScreenshotSection.muscles.rawValue)
                }

                NavigationLink {
                    ExerciseProgressView(exercise: exercise)
                } label: {
                    Label("View Progress", systemImage: "chart.line.uptrend.xyaxis")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("exercise.progress.open")

                if !exercise.volumeEligible {
                    volumeEligibilityNotice
                }

                if !exercise.directMuscles.isEmpty || !exercise.indirectMuscles.isEmpty || !exercise.stabilizerMuscles.isEmpty {
                    muscles
                }

                evidence

                if !exercise.localizedInstructions.isEmpty {
                    instructions.id(ScreenshotSection.instructions.rawValue)
                }

                attribution
            }
            .padding()
            // The marketing how-to capture needs enough room below the
            // instructions for them to align at the top of a tall phone.
            .padding(.bottom, screenshotSection == .instructions ? 420 : 0)
        }
        .task {
            #if DEBUG
            guard let screenshotSection else { return }
            try? await Task.sleep(for: .seconds(1.2))
            withAnimation(nil) {
                proxy.scrollTo(screenshotSection.rawValue, anchor: .top)
            }
            #endif
        }
        }
        .navigationTitle(exercise.name.localizedExerciseName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                CadenceToolbarIconButton(
                    systemImage: exercise.isFavorite ? "heart.fill" : "heart",
                    label: exercise.isFavorite ? "Remove from favorites" : "Add to favorites",
                    tint: exercise.isFavorite ? .pink : CadenceTheme.textSecondary,
                    accessibilityIdentifier: "detail.favorite") {
                        exercise.isFavorite.toggle()
                        try? context.save()
                    }
                if let onPick {
                    CadenceToolbarIconButton(
                        systemImage: actionSystemImage,
                        label: LocalizedStringKey(actionTitle),
                        accessibilityIdentifier: "detail.add") {
                            onPick(exercise)
                            if dismissesAfterPick { dismiss() }
                        }
                }
            }
        }
        .accessibilityIdentifier("exercise.detail")
        .sheet(isPresented: $showEditSheet) {
            CustomExerciseEditView(exercise: exercise)
        }
        .sheet(isPresented: $showExclusionSheet) {
            ExerciseSuggestionExclusionSheet(exercise: exercise)
        }
    }

    // MARK: Sections

    private var customEditBanner: some View {
        HStack {
            Image(systemName: "pencil.circle.fill")
                .foregroundStyle(CadenceTheme.accentText)
            VStack(alignment: .leading, spacing: 2) {
                Text("Custom Exercise")
                    .font(CadenceType.bodySemibold)
                Text("Tag muscles, equipment, and region so it counts in your stats.")
                    .font(CadenceType.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Edit") { showEditSheet = true }
                .buttonStyle(.borderedProminent).controlSize(.small)
        }
        .padding(12)
        .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
    }

    private var suggestionPreference: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Suggestion Preferences")
                .font(CadenceType.bodySemibold)
            if let record = activeExclusion {
                Label("Excluded from automatic suggestions", systemImage: "hand.raised.fill")
                    .font(CadenceType.body)
                    .foregroundStyle(.orange)
                Text("Reason: \(record.reason.displayName)")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
                Button("Allow This Exercise in Suggestions") {
                    try? ExerciseSuggestionExclusionStore.allow(record, in: context)
                    appModel.pushSettingsContext()
                }
                .buttonStyle(.bordered)
            } else {
                Text("This affects automatic suggestions only. The exercise remains available for manual plans and logging.")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
                Button("Don't Suggest This Exercise") {
                    showExclusionSheet = true
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityIdentifier("exercise.suggestionPreferences")
    }

    private var activeExclusion: ExerciseSuggestionExclusion? {
        let key = ExerciseSuggestionExclusionKey.forExercise(exercise)
        return exclusions.first { $0.isActive && $0.exerciseKey == key }
    }

    // MARK: - Image/Content Sections

    private var imageRow: some View {
        HStack(spacing: 8) {
            ForEach(imageURLs, id: \.self) { url in
                exerciseImage(url: url)
            }
            ForEach(Array(customImages.enumerated()), id: \.offset) { _, image in
                customExerciseImage(image)
            }
        }
        .accessibilityLabel("\(exercise.name) demonstration")
    }

    private func customExerciseImage(_ image: UIImage) -> some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(minHeight: 160)
            .overlay {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    @ViewBuilder
    private func exerciseImage(url: URL) -> some View {
        if let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .frame(minHeight: 160)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        } else {
            imagePlaceholder
        }
    }

    private var imagePlaceholder: some View {
        Color(.secondarySystemBackground)
            .overlay {
                VStack(spacing: 4) {
                    Image(systemName: "photo.slash")
                        .font(CadenceType.title).foregroundStyle(.secondary)
                    Text("Image not available")
                        .font(CadenceType.caption).foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 160)
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var facets: some View {
        FlowLayout(spacing: 8) {
            ForEach(exercise.displayFacetTags, id: \.self) { tag($0) }
        }
        .accessibilityElement(children: .combine)
    }

    private var muscles: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Muscle roles").font(CadenceType.bodySemibold)
            roleRow(String(localized: "Trains directly"), exercise.directMuscles)
            roleRow(String(localized: "Trains indirectly"), exercise.indirectMuscles)
            if !exercise.stabilizerMuscles.isEmpty { roleRow(String(localized: "Stabilises"), exercise.stabilizerMuscles) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A compact visual summary of the same volume roles used by the weekly
    /// ledger: primary muscles receive a full green bar, and indirect muscles
    /// receive a half yellow bar. This intentionally contains no set counts;
    /// set counts belong to a workout, not to an exercise definition.
    private var volumeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Volume").font(CadenceType.bodySemibold)
            ForEach(volumeMuscles, id: \.group) { muscle in
                HStack(spacing: 10) {
                    Text(muscle.group.displayName)
                        .font(CadenceType.body)
                        .frame(width: 116, alignment: .leading)
                    ProgressView(value: muscle.primary ? 1 : 0.5)
                        .tint(muscle.primary ? .green : .yellow)
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(muscle.primary ? "Primary" : "Indirect")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.green.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityIdentifier("exercise.volumeSummary")
    }

    private var volumeMuscles: [(group: MuscleGroup, primary: Bool)] {
        let direct = Set(exercise.directMuscles)
        let indirect = Set(exercise.indirectMuscles)
        return MuscleGroup.canonicalOrder.compactMap { group in
            if direct.contains(group) { return (group, true) }
            if indirect.contains(group) { return (group, false) }
            return nil
        }
    }

    private var volumeEligibilityNotice: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle.fill").foregroundStyle(.orange)
            Text("This movement is classified as non-volume-eligible, so its sets do not add to weekly muscle-volume totals. It can still be useful for power, conditioning, or skill work.")
                .font(CadenceType.caption)
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityIdentifier("exercise.volumeEligibilityNotice")
    }

    private var evidence: some View {
        VStack(alignment: .leading, spacing: 8) {
            if exercise.annotationConfidenceValue == nil {
                Text("Muscle roles for this movement are Cladiron’s own mapping — no published movement analysis is attached.")
                    .font(CadenceType.caption).foregroundStyle(.secondary)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("Direct sets count once toward weekly volume, indirect sets count half, and stabilisers count zero.")
                        .font(CadenceType.caption).foregroundStyle(.secondary)
                    CitationLink(citation: CitationRegistry.pellandDoseResponse2026, compact: true)
                }
                if exercise.annotationConfidenceValue == .medium {
                    Text("Attribution confidence: medium.").font(CadenceType.caption).foregroundStyle(.secondary)
                }
                ForEach(ExerciseEvidence.evidence(forPatternIDs: exercise.movementPatternIDs)) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.displayName).font(CadenceType.bodySemibold)
                        Text(item.summary).font(CadenceType.caption).foregroundStyle(.secondary)
                        CoachSourcesLink(citationIds: item.citationIDs, identifier: "exercise.evidence.\(item.id)")
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func roleRow(_ label: String, _ groups: [MuscleGroup]) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(CadenceType.bodySemibold).frame(width: 130, alignment: .leading)
            Text(groups.map(\.displayName).joined(separator: ", ")).foregroundStyle(.secondary)
        }
    }

    private var instructions: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Instructions").font(CadenceType.bodySemibold)
            ForEach(Array(exercise.localizedInstructions.enumerated()), id: \.offset) { i, step in
                HStack(alignment: .top, spacing: 8) {
                    Text("\(i + 1).").foregroundStyle(.secondary).monospacedDigit()
                    Text(step)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var attribution: some View {
        HStack(spacing: 4) {
            Text("Exercise data:")
                .font(CadenceType.caption).foregroundStyle(.tertiary)
            Link("free-exercise-db (source data and imagery)", destination: ExerciseLibrary.exerciseRepoURL)
                .font(CadenceType.caption)
            Text("/").font(CadenceType.caption).foregroundStyle(.tertiary)
            Link("free-exercise-db++ (annotations)", destination: ExerciseLibrary.exerciseAnnotationRepoURL)
                .font(CadenceType.caption).foregroundStyle(.tertiary)
        }
    }

    // MARK: Helpers

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(CadenceType.captionMedium)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(.tint.opacity(0.15), in: Capsule())
            .foregroundStyle(CadenceTheme.accentText)
    }
}
