import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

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
    @State private var pendingPick: Exercise?

    init(source: Exercise, onPick: @escaping (Exercise) -> Void) {
        self.source = source; self.onPick = onPick
        _selectedType = State(initialValue: source.trainingTypes.first ?? .strength)
    }

    private var topAlternatives: [ExerciseSimilarity.Result] {
        Array(results.filter { !$0.borrowed }.prefix(3))
    }

    var body: some View {
        if showSearch {
            ExercisePickerView(action: .swap, source: nil, onPick: onPick)
        } else {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                        Text("Swap \(source.name.localizedExerciseName)")
                            .cadenceFont(.title)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                        if let presenter {
                            typePicker(presenter)
                            if topAlternatives.isEmpty {
                                Text("No similar exercises found")
                                    .cadenceFont(.body)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                            } else {
                                VStack(spacing: 0) {
                                    ForEach(Array(topAlternatives.enumerated()), id: \.offset) { index, result in
                                        Button { preview(result) } label: { row(result) }
                                            .buttonStyle(.plain)
                                            .accessibilityIdentifier("swap.similar.\(result.candidate.name)")
                                        if index < topAlternatives.count - 1 { Divider() }
                                    }
                                }
                                .background(CadenceTheme.card,
                                            in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                                 style: .continuous))
                                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                            }
                        } else {
                            HStack(spacing: CadenceTheme.rowGap) {
                                ProgressView()
                                Text("Finding similar exercises…")
                                    .foregroundStyle(CadenceTheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 120)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("swap.loading")
                        }
                        Button {
                            showSearch = true
                        } label: {
                            HStack {
                                Text("Search all")
                                    .cadenceFont(.bodySemibold)
                                    .foregroundStyle(CadenceTheme.strength)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, CadenceTheme.cardInset)
                            .frame(minHeight: CadenceTheme.rowMinHeight)
                            .background(CadenceTheme.card,
                                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                             style: .continuous))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                        .accessibilityIdentifier("swap.searchAll")
                        Button(role: .destructive) {
                            dismiss()
                        } label: {
                            Text("Cancel")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CadenceSecondaryButtonStyle())
                        .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                        .accessibilityIdentifier("swap.cancel")
                    }
                    .padding(.top, CadenceTheme.pageTopInset)
                    .padding(.bottom, CadenceTheme.pageBottomInset)
                }
                .background(CadenceTheme.background.ignoresSafeArea())
                .navigationTitle(Text(verbatim: ""))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                    }
                }
            }
            .task(id: selectedType) { await refreshResults() }
            .sheet(item: $pendingPick) { exercise in
                NavigationStack {
                    ExerciseDetailView(
                        exercise: exercise,
                        actionTitle: String(localized: "Swap"),
                        actionSystemImage: "arrow.left.arrow.right",
                        onAddToWorkout: {
                            pendingPick = nil
                            commit(exercise)
                        })
                }
            }
        }
    }

    private func typePicker(_ presenter: ExerciseSwapPresenter) -> some View {
        Menu {
            ForEach(presenter.availableTypes, id: \.self) { type in
                Button {
                    selectedType = type
                } label: {
                    if type == selectedType {
                        Label(type.displayName, systemImage: "checkmark")
                    } else {
                        Text(type.displayName)
                    }
                }
            }
        } label: {
            HStack {
                Text("Type")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                Spacer(minLength: 8)
                Text(selectedType.displayName)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Image(systemName: "chevron.up.chevron.down")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cadenceStableMenu()
        .padding(.horizontal, CadenceTheme.pagePaddingCompact)
        .accessibilityIdentifier("swap.type")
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

    /// Resolve and show details first; swapping only happens from the detail
    /// screen's single bottom Swap button.
    private func preview(_ result: ExerciseSimilarity.Result) {
        guard let id = UUID(uuidString: result.candidate.id),
              let exercise = ExerciseCatalogSnapshot.exercise(id: id, in: context) else { return }
        pendingPick = exercise
    }

    private func commit(_ exercise: Exercise) {
        onPick(exercise)
        dismiss()
    }

    private func row(_ result: ExerciseSimilarity.Result) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text(result.candidate.name.localizedExerciseName)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: reasonLine(result))
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func reasonLine(_ result: ExerciseSimilarity.Result) -> String {
        let direct = result.candidate.direct.map(\.displayName)
        let indirect = result.candidate.indirect.map(\.displayName)
        if !direct.isEmpty {
            return String(localized: "Trains \(direct.joined(separator: " · "))")
        }
        if !indirect.isEmpty {
            return String(localized: "Helps \(indirect.joined(separator: " · "))")
        }
        return String(localized: "Similar movement")
    }
}
