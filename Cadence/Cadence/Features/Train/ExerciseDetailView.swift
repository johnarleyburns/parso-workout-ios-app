import SwiftUI
import SwiftData
import CoreGraphics
import CadenceCore
import CadenceExerciseImages
import CadencePhoneFeatures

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

    @Environment(\.displayScale) private var displayScale
    @State private var detailPhotos: [CGImage?] = []

    private var hasAnyMedia: Bool {
        !(exercise.imageName ?? "").isEmpty || !exercise.customPhotoData.isEmpty
    }

    var body: some View {
        CadenceAdaptivePage { _ in
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                if hasAnyMedia {
                    imageRow
                }
                if exercise.isCustom {
                    customEditBanner
                }
                if !exercise.localizedInstructions.isEmpty {
                    instructions.id(ScreenshotSection.instructions.rawValue)
                }
                if !exercise.directMuscles.isEmpty || !exercise.indirectMuscles.isEmpty {
                    MuscleCoverageDiagram(
                        direct: Set(exercise.directMuscles),
                        indirect: Set(exercise.indirectMuscles),
                        height: 190)
                        .accessibilityIdentifier("exercise.muscleDiagram")
                }
                if !volumeMuscles.isEmpty {
                    volumeSection.id(ScreenshotSection.muscles.rawValue)
                }
                if !exercise.volumeEligible {
                    volumeEligibilityNotice
                }
                if !exercise.directMuscles.isEmpty || !exercise.indirectMuscles.isEmpty || !exercise.stabilizerMuscles.isEmpty {
                    muscles
                }
                evidence
                facets
                suggestionPreference
                NavigationLink {
                    ExerciseProgressView(exercise: exercise)
                } label: {
                    Label("View Progress", systemImage: "chart.line.uptrend.xyaxis")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .accessibilityIdentifier("exercise.progress.open")
                attribution
            }
            .frame(maxWidth: 680, alignment: .leading)
            .padding(.top, CadenceTheme.pageTopInset)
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
                    .cadenceFont(.bodySemibold)
                Text("Tag muscles, equipment, and region so it counts in your stats.")
                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            }
            Spacer()
            Button("Edit") { showEditSheet = true }
                .buttonStyle(.borderedProminent).controlSize(.small)
        }
        .cadenceCard()
    }

    private var suggestionPreference: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Suggestion Preferences")
                .cadenceFont(.bodySemibold)
            if let record = activeExclusion {
                Label("Excluded from automatic suggestions", systemImage: "hand.raised.fill")
                    .cadenceFont(.body)
                    .foregroundStyle(.orange)
                Text("Reason: \(record.reason.displayName)")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                Button("Allow This Exercise in Suggestions") {
                    try? ExerciseSuggestionExclusionStore.allow(record, in: context)
                    appModel.pushSettingsContext()
                }
                .buttonStyle(.bordered)
            } else {
                Text("This affects automatic suggestions only. The exercise remains available for manual plans and logging.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                Button("Don't Suggest This Exercise") {
                    showExclusionSheet = true
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityIdentifier("exercise.suggestionPreferences")
    }

    private var activeExclusion: ExerciseSuggestionExclusion? {
        let key = ExerciseSuggestionExclusionKey.forExercise(exercise)
        return exclusions.first { $0.isActive && $0.exerciseKey == key }
    }

    // MARK: - Image/Content Sections

    private var imageRow: some View {
        HStack(alignment: .top, spacing: ExerciseCardLayoutPolicy.photoSpacing) {
            ForEach(0..<2, id: \.self) { position in
                detailPhotoSlot(position)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(exercise.name) demonstration")
        .accessibilityIdentifier("exercise.media")
        .task(id: photoTaskKey) {
            let count = exercise.customPhotoData.count
            let name = exercise.imageName
            let id = exercise.id
            var loaded: [CGImage?] = []
            for position in 0..<2 {
                let request = ExerciseImageSlotRequest.photo(
                    slotID: "detail.\(id.uuidString)",
                    exerciseID: id,
                    imageName: name,
                    customPhotoCount: count,
                    position: position,
                    pointWidth: 340,
                    pointHeight: 280,
                    scale: Double(displayScale))
                if request.expectsBundledOrCustomMedia {
                    loaded.append(await ExerciseImagePipeline.shared.image(
                        for: request, container: context.container))
                } else {
                    loaded.append(nil)
                }
            }
            guard !Task.isCancelled else { return }
            detailPhotos = loaded
        }
    }

    private var photoTaskKey: String {
        "\(exercise.id.uuidString)|\(exercise.imageName ?? "-")|\(exercise.customPhotoData.count)|\(displayScale)"
    }

    @ViewBuilder
    private func detailPhotoSlot(_ position: Int) -> some View {
        if detailPhotos.indices.contains(position), let image = detailPhotos[position] {
            Image(decorative: image, scale: 1, orientation: .up)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: 280)
                .clipShape(RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        } else {
            imagePlaceholder
        }
    }

    private var imagePlaceholder: some View {
        Color(.secondarySystemBackground)
            .overlay {
                VStack(spacing: 4) {
                    Image(systemName: "photo.slash")
                        .cadenceFont(.title).foregroundStyle(CadenceTheme.textSecondary)
                    Text("Image not available")
                        .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: 280, alignment: .center)
            .frame(minHeight: 160)
            .clipShape(RoundedRectangle(cornerRadius: CadenceTheme.cardRadius))
    }

    private var facets: some View {
        FlowLayout(spacing: 8) {
            ForEach(exercise.displayFacetTags, id: \.self) { tag($0) }
        }
        .accessibilityElement(children: .combine)
    }


}
