import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct ExerciseSwapView: View {
    let source: Exercise
    let onPick: (Exercise) -> Void
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var selectedType: ExerciseTrainingType
    @State private var showSearch = false
    /// Prepared once on a background context. This used to be a computed
    /// property that prepared all ~900 exercises and re-ranked them for every
    /// training type several times per render, on the main thread.
    @State private var presenter: ExerciseSwapPresenter?
    @State private var results: [ExerciseSimilarity.Result] = []

    init(source: Exercise, onPick: @escaping (Exercise) -> Void) {
        self.source = source; self.onPick = onPick
        _selectedType = State(initialValue: source.trainingTypes.first ?? .strength)
    }

    var body: some View {
        if showSearch {
            ExercisePickerView(action: .swap, source: nil, onPick: onPick)
        } else {
            NavigationStack {
                List {
                    Section {
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            Text("Swap with a similar exercise")
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            Text("Replacing: \(source.name.localizedExerciseName)")
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                        .padding(.vertical, 4)
                    }
                    if let presenter {
                        Section {
                            CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                                ForEach(presenter.availableTypes, id: \.self) { type in
                                    CadenceFilterPill(
                                        title: type.displayName,
                                        isSelected: selectedType == type) {
                                            selectedType = type
                                        }
                                        .accessibilityIdentifier("swap.type.\(type.rawValue)")
                                }
                            }
                        }
                        Section("Most similar") {
                            ForEach(results.filter { !$0.borrowed }) { result in
                                Button { pick(result) } label: { row(result) }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("swap.similar.\(result.candidate.name)")
                            }
                        }
                        if results.contains(where: \.borrowed) {
                            Section("Other types") {
                                ForEach(results.filter(\.borrowed)) { result in
                                    Button { pick(result) } label: { row(result) }
                                        .buttonStyle(.plain)
                                }
                            }
                        }
                    } else {
                        Section {
                            HStack(spacing: CadenceTheme.rowGap) {
                                ProgressView()
                                Text("Finding similar exercises…")
                                    .foregroundStyle(CadenceTheme.textSecondary)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("swap.loading")
                        }
                    }
                    Section {
                        Button { showSearch = true } label: {
                            Label("Search all exercises", systemImage: "magnifyingglass")
                                .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight,
                                       alignment: .leading)
                        }
                        .accessibilityIdentifier("swap.searchAll")
                    }
                }
                .listStyle(.insetGrouped)
                .navigationTitle("Swap Exercise")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                    }
                }
            }
            .task(id: selectedType) { await refreshResults() }
        }
    }

    /// Prepares the candidates once, then ranks for the selected type off the
    /// main thread.
    private func refreshResults() async {
        let type = selectedType
        if presenter == nil {
            let prepared = ExerciseSwapCandidates.prepared(source)
            presenter = await ExerciseSwapCandidates.presenter(source: prepared, container: context.container)
        }
        guard let presenter else { return }
        let ranked = await Task.detached(priority: .userInitiated) { presenter.results(for: type) }.value
        guard !Task.isCancelled, type == selectedType else { return }
        results = ranked.filter {
            EquipmentCatalog.allows(requiredSetup: $0.candidate.requiredSetup ?? [],
                                    allowed: settings.allowedEquipmentIDs)
        }
    }

    /// The stored exercise is read only when picked.
    private func pick(_ result: ExerciseSimilarity.Result) {
        guard let id = UUID(uuidString: result.candidate.id),
              let exercise = ExerciseCatalogSnapshot.exercise(id: id, in: context) else { return }
        onPick(exercise)
        dismiss()
    }

    private func row(_ result: ExerciseSimilarity.Result) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ExerciseThumbnail(
                imageName: ExerciseLibrary.byName[result.candidate.name.lowercased()]?.imageName,
                exerciseID: UUID(uuidString: result.candidate.id),
                slotID: "swap.\(result.candidate.id)",
                accessibilityIdentifierSuffix: result.candidate.id)
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                HStack(alignment: .firstTextBaseline) {
                    Text(result.candidate.name.localizedExerciseName)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Text("\(Int((result.score * 100).rounded()))%")
                        .cadenceFont(.captionMonospaced)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                Text("\(result.candidate.direct.map(\.displayName).joined(separator: ", ")) · indirect: \(result.candidate.indirect.map(\.displayName).joined(separator: ", "))")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}
