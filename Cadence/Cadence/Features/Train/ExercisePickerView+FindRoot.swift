import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ExercisePickerView {
    /// Find root (SPEC §4.13): title, search field, and four rows with dynamic
    /// counts. Selecting a row enters the existing exercise/routine/pose list;
    /// the back button returns here without losing the underlying catalogs.
    @ViewBuilder
    var standardBodyRoot: some View {
        Group {
            if isFind && findShowsLanding {
                findLandingBody
            } else {
                findListBody
            }
        }
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle(findNavigationTitle)
        .navigationBarTitleDisplayMode(usesFindLayout || isFind ? .large : .inline)
        .navigationDestination(for: ExerciseDetailRoute.self) { routeDestination($0) }
        .toolbar { findToolbar }
        .onReceive(NotificationCenter.default.publisher(for: .cadenceFindExerciseSearch)) { note in
            guard isFind else { return }
            let text = note.object as? String ?? ""
            findRootSearch = text
            query = text
            findContent = .exercises
            findShowsLanding = false
            selectFindScope(.all)
            autoFocusSearchAfterLanding()
        }
        .sheet(isPresented: $findSettingsPresented) {
            NavigationStack { SettingsView() }
        }
    }

    private var findNavigationTitle: String {
        if isFind {
            return findShowsLanding ? String(localized: "Find") : findContent.title
        }
        return action.navigationTitle
    }

    func autoFocusSearchAfterLanding() {
        Task { @MainActor in
            await Task.yield()
            isSearchFocused = true
        }
    }

    private var findLandingBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityHidden(true)
                    TextField(LocalizedStringKey("Search"), text: $findRootSearch)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .textFieldStyle(.plain)
                        .submitLabel(.search)
                        .onSubmit { openSearchFromLanding(findRootSearch) }
                        .onChange(of: findRootSearch) { _, newValue in
                            guard !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                                return
                            }
                            openSearchFromLanding(newValue)
                        }
                        .accessibilityIdentifier("find.searchField")
                }
                .padding(.horizontal, CadenceTheme.cardInset)
                .frame(minHeight: 48)
                .background(CadenceTheme.card,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                landingRowsCard
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .padding(.bottom, CadenceTabBarClearance.scrollContentBottom)
        }
        .accessibilityIdentifier("find.landing")
    }

    private var landingRowsCard: some View {
        let rows = RedesignFindPresenter.rows(
            exerciseCount: catalog.isLoaded ? catalog.entries.count : nil,
            poseCount: activeYogaCatalog?.poses.count,
            strengthRoutineCount: builtInStrengthRoutineCount.map { $0 + customRoutines.count },
            yogaRoutineCount: activeYogaCatalog.map { $0.routines.count + customYogaRoutines.count })
        return VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                Button {
                    Haptics.selection()
                    openFindSection(kind(for: row.id))
                } label: {
                    HStack(spacing: 8) {
                        Text(verbatim: row.title)
                            .cadenceFont(.bodyMedium)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Spacer(minLength: 8)
                        if let value = row.value, !value.isEmpty {
                            Text(verbatim: value)
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textSecondary)
                        }
                        Image(systemName: "chevron.right")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("find.root.\(row.id)")
                if index < rows.count - 1 {
                    Divider().padding(.leading, CadenceTheme.cardInset)
                }
            }
        }
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
        .accessibilityIdentifier("find.root.rows")
    }

    private func kind(for rowID: String) -> FindContentKind {
        switch rowID {
        case "strengthRoutines": return .strengthRoutines
        case "poses": return .poses
        case "yogaRoutines": return .yogaRoutines
        default: return .exercises
        }
    }

    func openFindSection(_ kind: FindContentKind) {
        findContent = kind
        findShowsLanding = false
        if kind == .exercises {
            selectFindScope(.all)
        } else {
            isSearchFocused = false
        }
        if kind == .poses || kind == .yogaRoutines {
            Task { await loadYogaCatalogIfNeeded() }
        }
    }

    func loadFindRoutineCountIfNeeded() async {
        guard isFind, builtInStrengthRoutineCount == nil else { return }
        let count = await Task.detached(priority: .utility) {
            WorkoutRoutineCatalog.all.reduce(0) { $0 + $1.plans.count }
        }.value
        guard !Task.isCancelled else { return }
        builtInStrengthRoutineCount = count
    }

    private func openSearchFromLanding(_ text: String) {
        query = text
        findContent = .exercises
        findShowsLanding = false
        selectFindScope(.all)
        autoFocusSearchAfterLanding()
    }

    func returnToFindLanding() {
        findShowsLanding = true
        query = ""
        findRootSearch = ""
        isSearchFocused = false
    }
}
