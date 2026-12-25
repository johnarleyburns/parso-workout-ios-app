import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ExercisePickerView {
    /// The active dimension's wrapping values plus wrapping removable chips.
    /// Mode and the secondary dimension live in `filterMenu`.
    var browseControls: some View {
        VStack(alignment: .leading, spacing: 4) {
            if usesFindLayout {
                primaryFacetRow
            } else if trimmedQuery.isEmpty && selectedTab == .browse { primaryFacetRow }
            if !usesFindLayout && filterState.hasFacets { activeConstraintChips }
            if !usesFindLayout && !trimmedQuery.isEmpty && filterState.hasFacets {
                Button { clearFacets() } label: {
                    Label("Search all exercises", systemImage: "magnifyingglass")
                        .frame(minHeight: ExerciseFilterAccessibility.minimumHitTarget.cgFloat)
                }
                .buttonStyle(.bordered)
                .accessibilityHint("Removes the muscle group and equipment filters and keeps your search")
                .accessibilityIdentifier("picker.searchAll")
            }
        }
        .listRowInsets(EdgeInsets(top: 1, leading: 16, bottom: 2, trailing: 16))
        .listRowBackground(Color.clear)
    }

    var showsBrowseControls: Bool {
        if usesFindLayout { return findScope == .equipment || findScope == .muscleGroup }
        if trimmedQuery.isEmpty { return selectedTab == .browse }
        return filterState.hasFacets
    }

    /// The active dimension's values, e.g. muscle groups when browsing by muscle group.
    var primaryFacetRow: some View {
        CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
            switch browseMode {
            case .byMuscleGroup:
                if !usesFindLayout {
                    chip(String(localized: "All"), active: selectedGroup == nil) { selectedGroup = nil }
                        .accessibilityIdentifier("picker.filter.all")
                }
                ForEach(availableGroups) { group in
                    chip(group.displayName, active: selectedGroup == group) {
                        selectedGroup = usesFindLayout ? group : ((selectedGroup == group) ? nil : group)
                    }
                    .accessibilityIdentifier("picker.filter.\(group.rawValue)")
                }
            case .byEquipment:
                if !usesFindLayout {
                    chip(String(localized: "All"), active: selectedEquipment == nil) { selectedEquipment = nil }
                        .accessibilityIdentifier("picker.equip.all")
                }
                ForEach(availableEquipment) { eq in
                    chip(eq.displayName, active: selectedEquipment == eq) {
                        selectedEquipment = usesFindLayout ? eq : ((selectedEquipment == eq) ? nil : eq)
                    }
                    .accessibilityIdentifier("picker.equip.\(eq.rawValue)")
                }
            }
        }
    }

    /// Individually removable chips for each active constraint, plus Clear all.
    var activeConstraintChips: some View {
        WrappingChipLayout(spacing: 8) {
            if let eq = selectedEquipment {
                removableChip(eq.displayName) { selectedEquipment = nil }
                    .accessibilityIdentifier("picker.active.equip")
            }
            if let group = selectedGroup {
                removableChip(group.displayName) { selectedGroup = nil }
                    .accessibilityIdentifier("picker.active.group")
            }
            Button { clearAll() } label: {
                Text("Clear all")
                    .cadenceFont(.bodyMedium)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityIdentifier("picker.clearAll")
        }
    }

    func removableChip(_ label: String, _ remove: @escaping () -> Void) -> some View {
        Button { Haptics.selection(); remove() } label: {
            HStack(spacing: 4) {
                Text(label)
                Image(systemName: "xmark.circle.fill")
            }
            .cadenceFont(.bodyMedium)
            .padding(.horizontal, CGFloat(LayoutMetrics.chipHorizontalPadding))
            .frame(minWidth: CGFloat(LayoutMetrics.chipMinHeight),
                   minHeight: CGFloat(LayoutMetrics.chipMinHeight))
            .background(CadenceTheme.accent, in: Capsule())
            .foregroundStyle(CadenceTheme.onAccent)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ExerciseFilterAccessibility.removeChipLabel(label))
        .accessibilityAddTraits(.isSelected)
    }

    /// The picker's scope and facets live in one menu instead of carving a
    /// dedicated row out of the screen. Browse is the default checked scope.
    var filterMenu: some View {
        Menu {
            if usesFindLayout {
                Picker("Show exercises", selection: Binding(
                    get: { findScope }, set: { selectFindScope($0) })) {
                    ForEach(FindScope.allCases) { scope in
                        Text(scope.title).tag(scope)
                    }
                }
                .pickerStyle(.inline)
            } else {
                Picker("Show", selection: $selectedTab) {
                    Text("Browse").tag(PickerTab.browse)
                    Text("Recents").tag(PickerTab.recents)
                    Text("Popular").tag(PickerTab.popular)
                }
                .pickerStyle(.inline)
                Divider()
                if trimmedQuery.isEmpty && selectedTab == .browse {
                    Picker("Browse by", selection: $browseMode) {
                        Text("Muscle Group").tag(BrowseMode.byMuscleGroup)
                        Text("Equipment").tag(BrowseMode.byEquipment)
                    }
                }
                if !trimmedQuery.isEmpty || browseMode == .byEquipment, selectedTab == .browse || !trimmedQuery.isEmpty {
                    Picker("Muscle group", selection: Binding(
                        get: { selectedGroup },
                        set: { selectedGroup = $0 })) {
                        ForEach(menuGroups) { Text($0.displayName).tag(Optional($0)) }
                    }
                }
                if !trimmedQuery.isEmpty || (browseMode == .byMuscleGroup && selectedGroup != nil) {
                    Picker("Equipment", selection: Binding(
                        get: { selectedEquipment },
                        set: { selectedEquipment = $0 })) {
                        ForEach(menuEquipment) { Text($0.displayName).tag(Optional($0)) }
                    }
                }
                if filterState.hasFacets {
                    Button("Clear all", role: .destructive) { clearAll() }
                }
            }
            Divider()
            Button { equipmentRestrictionsPresented = true } label: {
                Label("Restrict Equipment", systemImage: "checklist")
            }
            .accessibilityIdentifier("picker.restrictEquipment")
        } label: {
            Label(usesFindLayout ? findScope.title : String(localized: "Filter"), systemImage: filterState.hasFacets
                  ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                .frame(minWidth: 44, minHeight: 44)
        }
        .cadenceStableMenu()
        .accessibilityLabel("Filter exercises")
        .accessibilityIdentifier("picker.filterMenu")
    }

    var menuGroups: [MuscleGroup] {
        if !trimmedQuery.isEmpty { return MuscleGroup.canonicalOrder }
        return availableGroups
    }

    var menuEquipment: [Equipment] {
        if !trimmedQuery.isEmpty { return Equipment.allCases }
        return availableEquipment
    }

    func clearAll() {
        var state = filterState
        state.clearAll()
        selectedTab = .browse; selectedGroup = state.group; selectedEquipment = state.equipment
    }

    func clearFacets() {
        if usesFindLayout { selectFindScope(.all); return }
        var state = filterState
        state.clearFacets()
        selectedGroup = state.group; selectedEquipment = state.equipment
    }

    func chip(_ label: String, active: Bool, _ tap: @escaping () -> Void) -> some View {
        CadenceFilterPill(title: label, isSelected: active, action: tap)
    }

    // MARK: Empty states

    @ViewBuilder
    var noMatchesView: some View {
        if filterState.hasFacets {
            ContentUnavailableView {
                Label("No matches under current filters", systemImage: "line.3.horizontal.decrease.circle")
            } description: {
                let facets = [selectedEquipment?.displayName, selectedGroup?.displayName].compactMap { $0 }
                Text(trimmedQuery.isEmpty
                     ? "Nothing matches \(facets.joined(separator: " + "))."
                     : "No results for \u{201C}\(trimmedQuery)\u{201D} with \(facets.joined(separator: " + ")).")
            } actions: {
                Button("Clear filters") { clearFacets() }
                    .accessibilityIdentifier("picker.clearFilters")
            }
        } else {
            ContentUnavailableView.search(text: trimmedQuery)
        }
    }

    // MARK: Rows

    @ViewBuilder
    func exerciseRow(_ ex: ExerciseCatalogEntry,
                     expansion: RowExpansion<UUID>,
                     onToggle: @escaping (UUID) -> Void) -> some View {
        if action == .swap {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    onToggle(ex.id)
                } label: {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ex.localizedDisplayName)
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            if let muscles = muscleSubtitle(ex) {
                                Text(muscles)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .lineLimit(2)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: expansion.isExpanded(ex.id) ? "chevron.up" : "chevron.down")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("picker.row.\(ex.name)")
                if expansion.isExpanded(ex.id) {
                    Button {
                        path.append(ExercisePickerView.ExerciseDetailRoute.exercise(ex.id))
                    } label: {
                        Text("Details")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.accentText)
                            .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget,
                                   alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("picker.swapDetails.\(ex.name)")
                }
            }
        } else {
            ExercisePhotoExpansionRow(
                imageName: ex.imageName,
                exerciseID: ex.id,
                customPhotoCount: ex.customPhotoCount,
                muscleRoles: ex.directMuscleGroups.isEmpty && ex.indirectMuscleGroups.isEmpty
                    ? nil
                    : MovementMuscleRoles(direct: ex.directMuscleGroups,
                                          indirect: ex.indirectMuscleGroups),
                isExpanded: expansion.isExpanded(ex.id),
                accessibilityIdentifier: "picker.photo.toggle.\(ex.id.uuidString)",
                onToggle: { onToggle(ex.id) }
            ) {
                exerciseLink(ex)
            }
        }
    }

    func exerciseLink(_ ex: ExerciseCatalogEntry) -> some View {
        Button {
            if directPick {
                pick(ex)
            } else {
                path.append(ExercisePickerView.ExerciseDetailRoute.exercise(ex.id))
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(ex.localizedDisplayName)
                        if ex.isCustom {
                            Text("Custom").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                        }
                    }
                    if let muscles = muscleSubtitle(ex) {
                        Text(muscles)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: directPick ? "plus.circle.fill" : "info.circle")
                    .foregroundStyle(.tint)
                    .accessibilityIdentifier(directPick
                                             ? "picker.add.\(ex.name)"
                                             : "picker.info.\(ex.name)")
                    .accessibilityLabel(directPick
                                        ? "Add \(ex.name)"
                                        : "View \(ex.name) details")
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .matchedTransitionSource(id: ex.id, in: searchTransition)
        .accessibilityIdentifier("picker.row.\(ex.name)")
        .accessibilityHint(directPick ? "Adds \(ex.localizedDisplayName) to the workout" : "")
    }

    /// Rows are catalog values; the stored exercise is read only when picked.
    func pick(_ entry: ExerciseCatalogEntry) {
        guard let exercise = ExerciseCatalogSnapshot.exercise(id: entry.id, in: context) else { return }
        finish(with: exercise)
    }

    /// Picker modes complete and dismiss; Find opens read-only detail.
    func finish(with exercise: Exercise) {
        switch ExerciseSelectionPolicy.outcome(isPlanning: isFind) {
        case .completeAndDismiss:
            completion?(exercise)
            dismiss()
        case .openDetail:
            path.append(.exercise(exercise.id))
        }
    }

}

private extension Double { var cgFloat: CGFloat { CGFloat(self) } }
