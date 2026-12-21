import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// One saved Yoga routine plus its resolved plan, used by Find's Yoga Routines
/// pill. The plan is decoded once per row so the list can show minutes, poses,
/// and level without a second navigation step.
struct FindYogaPlanRow: Identifiable {
    let routine: CustomYogaRoutine
    let plan: YogaRoutinePlan
    var id: UUID { routine.id }
}

extension ExercisePickerView {
    func loadYogaCatalogIfNeeded() async {
        guard isFind,
              yogaCatalog == nil,
              findShowsLanding || findContent == .poses || findContent == .yogaRoutines
        else { return }
        yogaCatalogFailed = false
        do {
            yogaCatalog = try await YogaCatalogCache.shared.catalog()
        } catch {
            yogaCatalogFailed = true
        }
    }

    var activeYogaCatalog: YogaCatalog? {
        yogaCatalog?.adding(customPoses: customYogaPoses.map(\.yogaPose))
    }

    var findYogaPoses: [YogaPose] {
        guard let yogaCatalog = activeYogaCatalog else { return [] }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let poses = yogaCatalog.poses.values.filter { pose in
            guard !trimmed.isEmpty else { return true }
            let text = pose.text(for: locale.identifier)
            return text.name.localizedCaseInsensitiveContains(trimmed)
                || pose.englishName.localizedCaseInsensitiveContains(trimmed)
                || pose.sanskritName.localizedCaseInsensitiveContains(trimmed)
                || pose.category.localizedCaseInsensitiveContains(trimmed)
        }
        return poses.sorted {
            $0.text(for: locale.identifier).name
                .localizedStandardCompare($1.text(for: locale.identifier).name) == .orderedAscending
        }
    }

    var findYogaRoutinePlans: [YogaRoutinePlan] {
        guard let yogaCatalog = activeYogaCatalog else { return [] }
        let plans = YogaRoutinePlanBuilder.plans(catalog: yogaCatalog, locale: locale.identifier)
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return plans }
        return plans.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed)
                || $0.summary.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var findCustomYogaPlans: [FindYogaPlanRow] {
        guard let yogaCatalog = activeYogaCatalog else { return [] }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return customYogaRoutines.compactMap { routine in
            guard trimmed.isEmpty || routine.name.localizedCaseInsensitiveContains(trimmed),
                  let plan = try? CustomYogaRoutineStore.plan(for: routine, catalog: yogaCatalog)
            else { return nil }
            return FindYogaPlanRow(routine: routine, plan: plan)
        }
    }

    @ViewBuilder
    var yogaPosesListContent: some View {
        if activeYogaCatalog == nil {
            yogaCatalogStatusSection
        } else {
            if let countText = RedesignFindPresenter.poseCountText(
                activeYogaCatalog?.poses.count) {
                Section {
                    Text(verbatim: countText)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityIdentifier("find.poses.count")
                }
            }
            Section {
                Button {
                    creator = .pose
                } label: {
                    Label("New pose", systemImage: "plus.circle.fill")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .accessibilityIdentifier("find.yogaPose.new")
                if !findYogaPhotoPoses.isEmpty {
                    HStack {
                        Spacer(minLength: 0)
                        ExpandAllControl(allExpanded: allYogaPosesExpanded,
                                         identifier: "find.yogaPose.toggleAll",
                                         onToggle: toggleAllYogaPoses)
                    }
                    .listRowInsets(EdgeInsets(top: 1, leading: 16,
                                              bottom: 2, trailing: 16))
                    .listRowBackground(Color.clear)
                }
            }

            if findYogaPoses.isEmpty {
                Section {
                    ContentUnavailableView.search(text: query)
                }
            } else {
                Section {
                    ForEach(findYogaPoses) { pose in
                        YogaPoseBrowserRow(
                            pose: pose,
                            text: pose.text(for: locale.identifier),
                            isExpanded: yogaPoseExpansion.isExpanded(pose.id),
                            identifierPrefix: "find.yogaPose",
                            onSelect: nil,
                            onToggle: {
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    yogaPoseExpansion.toggle(pose.id)
                                }
                            },
                            onInfo: { yogaPoseInfo = pose })
                    }
                } header: {
                    Text("Poses")
                }
            }
        }
    }

    /// Expand all reveals only photographs, matching Find's exercise photo
    /// strip. Rows without a photo have no chevron and stay unchanged.
    var findYogaPhotoPoses: [YogaPose] {
        findYogaPoses.filter { $0.media != nil }
    }

    var allYogaPosesExpanded: Bool {
        yogaPoseExpansion.isAllExpanded(findYogaPhotoPoses.map(\.id))
    }

    func toggleAllYogaPoses() {
        withAnimation(.easeInOut(duration: 0.18)) {
            if allYogaPosesExpanded {
                yogaPoseExpansion.collapseAll()
            } else {
                yogaPoseExpansion.expandAll(findYogaPhotoPoses.map(\.id))
            }
        }
    }

    @ViewBuilder
    var yogaRoutinesListContent: some View {
        if let catalog = activeYogaCatalog {
            Section {
                Button {
                    yogaEditor = .new
                } label: {
                    Label("New Yoga Routine", systemImage: "plus.circle.fill")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .accessibilityIdentifier("find.yogaRoutine.new")
            }

            if findCustomYogaPlans.isEmpty && findYogaRoutinePlans.isEmpty {
                Section {
                    ContentUnavailableView.search(text: query)
                }
            } else {
                if !findCustomYogaPlans.isEmpty {
                    Section("My yoga routines") {
                        ForEach(findCustomYogaPlans) { row in
                            NavigationLink {
                                CustomYogaRoutineDetailView(
                                    routineID: row.routine.id,
                                    catalog: catalog,
                                    onEdit: { payload in
                                        yogaEditor = .edit(routineID: row.routine.id,
                                                           payload: payload)
                                    })
                            } label: {
                                YogaRoutineSummaryRow(plan: row.plan, isCustom: true)
                            }
                            .accessibilityIdentifier(
                                "find.yogaRoutine.custom.\(row.routine.id.uuidString)")
                        }
                    }
                }

                if !findYogaRoutinePlans.isEmpty {
                    Section("Yoga routines") {
                        ForEach(findYogaRoutinePlans) { plan in
                            NavigationLink {
                                YogaRoutineDetailView(plan: plan, catalog: catalog)
                            } label: {
                                YogaRoutineSummaryRow(plan: plan, isCustom: false)
                            }
                            .accessibilityIdentifier("find.yogaRoutine.\(plan.id)")
                        }
                    }
                }
            }
        } else {
            yogaCatalogStatusSection
        }
    }

    @ViewBuilder
    var yogaCatalogStatusSection: some View {
        if yogaCatalogFailed {
            Section {
                ContentUnavailableView {
                    Label("Try Again", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("The bundled yoga catalog could not be loaded.")
                } actions: {
                    Button("Try Again") {
                        Task { await loadYogaCatalogIfNeeded() }
                    }
                }
            }
        } else {
            Section {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Loading...")
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("find.yoga.loading")
            }
        }
    }
}
