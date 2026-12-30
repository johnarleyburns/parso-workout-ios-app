import SwiftUI
import SwiftData
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Exercise page (SPEC §4.13): large name, muscle pill, always-present large
/// Start/Finish pair, MAIN/HELPING muscles, Steps and History rows, and one
/// primary Add to workout action. Existing detail sections stay reachable in
/// sheets and in the top-right menu.
struct ExerciseDetailView: View {
    enum ScreenshotSection: String {
        case muscles
        case instructions
    }

    let exercise: Exercise
    var actionTitle: String = "Add to workout"
    var actionSystemImage: String = "plus"
    var onPick: ((Exercise) -> Void)?
    /// Modal pickers pop after picking; Find's read-only detail stays put.
    var dismissesAfterPick = true
    var onAddToWorkout: (() -> Void)? = nil
    /// Add exercise only: replaces this page with the next suggestion.
    var onSuggestAnother: (() -> Void)? = nil
    var canSuggestAnother = true
    /// Debug-only anchor used by the marketing screenshot route.
    var screenshotSection: ScreenshotSection? = nil

    @Environment(\.modelContext) var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) var appModel
    @Environment(AppSettings.self) var settings

    @State var showEditSheet = false
    @State var showExclusionSheet = false
    @State var showStepsSheet = false
    @State var showDetailsSheet = false
    @State var showPreferencesSheet = false
    @State private var historyDate: Date?
    @Query var exclusions: [ExerciseSuggestionExclusion]

    private var displayedName: String { exercise.name.localizedExerciseName }

    private var musclePills: RedesignExerciseMusclePills {
        RedesignExerciseDetailPresenter.musclePills(
            direct: exercise.directMuscles,
            indirect: exercise.indirectMuscles)
    }

    private var historyText: String {
        RedesignExerciseDetailPresenter.historyValue(latestDate: historyDate)
    }

    private var hasAddAction: Bool { onPick != nil || onAddToWorkout != nil }

    var body: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    header
                    imageRow
                    muscleCard
                    rowsCard
                    if !exercise.localizedInstructions.isEmpty {
                        Color.clear.frame(height: 1)
                            .id(ScreenshotSection.instructions.rawValue)
                    }
                    if !volumeMuscles.isEmpty {
                        Color.clear.frame(height: 1)
                            .id(ScreenshotSection.muscles.rawValue)
                    }
                    attribution
                }
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, hasAddAction ? 96 : CadenceTheme.pageBottomInset)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                CadenceCircleButton(systemImage: "chevron.left",
                                    label: "Back",
                                    accessibilityIdentifier: "detail.back") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if let onSuggestAnother {
                        Button {
                            Haptics.selection()
                            onSuggestAnother()
                        } label: {
                            Label("Suggest another", systemImage: "arrow.triangle.2.circlepath")
                        }
                        .disabled(!canSuggestAnother)
                        .accessibilityIdentifier("detail.suggestAnother")
                    }
                    Button {
                        exercise.isFavorite.toggle()
                        try? context.save()
                    } label: {
                        Label(exercise.isFavorite ? "Remove from favorites" : "Add to favorites",
                              systemImage: exercise.isFavorite ? "heart.fill" : "heart")
                    }
                    .accessibilityIdentifier("detail.favorite")
                    Button {
                        showPreferencesSheet = true
                    } label: {
                        Label("Suggestion Preferences", systemImage: "hand.raised")
                    }
                    if exercise.isCustom {
                        Button {
                            showEditSheet = true
                        } label: {
                            Label("Edit custom exercise", systemImage: "pencil")
                        }
                    }
                    Button {
                        showDetailsSheet = true
                    } label: {
                        Label("Details", systemImage: "info.circle")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .frame(width: CadenceTheme.circleButtonDiameter,
                               height: CadenceTheme.circleButtonDiameter)
                        .background(CadenceTheme.card, in: Circle())
                        .contentShape(Circle())
                }
                .cadenceStableMenu()
                .accessibilityLabel("More")
                .accessibilityIdentifier("detail.more")
            }
        }
        .safeAreaInset(edge: .bottom) {
            if hasAddAction {
                CadenceBottomBar {
                    CadencePrimaryButton(title: LocalizedStringKey(actionTitle),
                                         systemImage: actionSystemImage,
                                         tint: CadenceTheme.strength) {
                        Haptics.selection()
                        if let onAddToWorkout {
                            onAddToWorkout()
                        } else if let onPick {
                            onPick(exercise)
                            if dismissesAfterPick { dismiss() }
                        }
                    }
                    .accessibilityIdentifier("detail.add")
                }
            }
        }
        .task(id: exercise.id) {
            let container = context.container
            let exerciseID = exercise.id
            let rule = settings.prRule
            let formula = settings.formula
            let latest = await Task.detached(priority: .utility) { () -> Date? in
                let background = ModelContext(container)
                var descriptor = FetchDescriptor<Exercise>(
                    predicate: #Predicate { $0.id == exerciseID })
                descriptor.fetchLimit = 1
                guard let resolved = (try? background.fetch(descriptor))?.first else {
                    return nil
                }
                return WorkoutRepository.trendSeries(for: resolved, rule: rule,
                                                     formula: formula).map(\.date).max()
            }.value
            guard !Task.isCancelled else { return }
            historyDate = latest
            // The capture of the written steps opens their sheet.
            if screenshotSection == .instructions { showStepsSheet = true }
        }
        .sheet(isPresented: $showEditSheet) {
            CustomExerciseEditView(exercise: exercise)
        }
        .sheet(isPresented: $showExclusionSheet) {
            ExerciseSuggestionExclusionSheet(exercise: exercise)
        }
        .sheet(isPresented: $showStepsSheet) {
            detailSheet(title: "Steps") { instructions }
        }
        .sheet(isPresented: $showPreferencesSheet) {
            detailSheet(title: "Suggestion Preferences") {
                suggestionPreference
            }
        }
        .sheet(isPresented: $showDetailsSheet) {
            detailSheet(title: "Details") { detailsContent }
        }
        .accessibilityIdentifier("exercise.detail")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: displayedName)
                .cadenceFont(.screenTitle)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("exercise.name")
            if let main = musclePills.main.first {
                Text(verbatim: main)
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.strength)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 28)
                    .background(CadenceTheme.strength.opacity(0.16), in: Capsule())
                    .accessibilityIdentifier("exercise.mainMusclePill")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var muscleCard: some View {
        HStack(alignment: .center, spacing: CadenceTheme.cardInset) {
            MuscleCoverageDiagram(
                direct: Set(exercise.directMuscles),
                indirect: Set(exercise.indirectMuscles),
                height: 140,
                showsLabels: false,
                showsLegend: false)
                .accessibilityIdentifier("exercise.muscleDiagram")
                .frame(maxWidth: 150)
            VStack(alignment: .leading, spacing: 10) {
                if !musclePills.main.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("MAIN")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                        CadenceFlowLayout(spacing: 6) {
                            ForEach(musclePills.main, id: \.self) { name in
                                musclePill(name, main: true)
                            }
                        }
                    }
                }
                if !musclePills.helping.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("HELPING")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                        CadenceFlowLayout(spacing: 6) {
                            ForEach(musclePills.helping, id: \.self) { name in
                                musclePill(name, main: false)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(CadenceTheme.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
        .accessibilityIdentifier("exercise.muscleCard")
    }

    private func musclePill(_ name: String, main: Bool) -> some View {
        Text(verbatim: name)
            .cadenceFont(.captionSemibold)
            .foregroundStyle(main ? CadenceTheme.onStrength : CadenceTheme.textPrimary)
            .padding(.horizontal, 10)
            .frame(minHeight: 28)
            .background(main ? CadenceTheme.strength : CadenceTheme.elevated, in: Capsule())
    }

    private var rowsCard: some View {
        VStack(spacing: 0) {
            rowButton(title: "Steps", value: nil, identifier: "exercise.row.steps") {
                showStepsSheet = true
            }
            Divider().padding(.leading, CadenceTheme.cardInset)
            NavigationLink {
                ExerciseProgressView(exercise: exercise)
            } label: {
                rowLabel(title: "History", value: historyText, showsChevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("exercise.progress.open")
        }
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
    }

    private func rowButton(title: LocalizedStringKey, value: String?,
                           identifier: String,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            rowLabel(title: title, value: value, showsChevron: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private func rowLabel(title: LocalizedStringKey, value: String?,
                          showsChevron: Bool) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .cadenceFont(.bodyMedium)
                .foregroundStyle(CadenceTheme.textPrimary)
            Spacer(minLength: 8)
            if let value, !value.isEmpty {
                Text(verbatim: value)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .contentShape(Rectangle())
    }

    // MARK: - Image/Content Sections

    /// Always shows the Start/Finish pair with neutral placeholders when no
    /// bundled or custom photo exists (SPEC §4.13 / §9.5).
    private var imageRow: some View {
        VStack(spacing: 6) {
            ExercisePhotoRow(
                imageName: exercise.imageName
                    ?? ExerciseLibrary.template(matching: exercise.name)?.imageName,
                exerciseID: exercise.id,
                customPhotoCount: exercise.customPhotoData.count,
                slotPrefix: "detail.photo",
                fixedHeight: 168)
            HStack(spacing: ExerciseCardLayoutPolicy.photoSpacing) {
                Text("Start position")
                    .cadenceFont(.caption)
                    .frame(maxWidth: .infinity)
                Text("Finish position")
                    .cadenceFont(.caption)
                    .frame(maxWidth: .infinity)
            }
            .foregroundStyle(CadenceTheme.textSecondary)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(exercise.name) demonstration")
        .accessibilityIdentifier("exercise.media")
    }

    var facets: some View {
        FlowLayout(spacing: 8) {
            ForEach(exercise.displayFacetTags, id: \.self) { tag($0) }
        }
        .accessibilityElement(children: .combine)
    }
}
