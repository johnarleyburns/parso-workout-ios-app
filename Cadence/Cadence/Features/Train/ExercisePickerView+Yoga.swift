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
        yogaPrepared?.catalog ?? yogaCatalog
    }

    /// Everything the Find Yoga pills need from the catalog, custom poses, and
    /// saved routines. Rebuilt off the main actor only when those inputs change.
    var yogaLibraryInputKey: String {
        let catalogStamp = yogaCatalog.map {
            "\($0.schemaVersion):\($0.poses.count):\($0.routines.count)"
        } ?? "loading"
        let poses = customYogaPoses.map {
            "\($0.id.uuidString):\($0.updatedAt.timeIntervalSince1970):\($0.imageData?.count ?? 0)"
        }.joined(separator: ",")
        let routines = customYogaRoutines.map {
            "\($0.id.uuidString):\($0.updatedAt.timeIntervalSince1970):\($0.payloadData.count):\($0.payloadVersion)"
        }.joined(separator: ",")
        return "\(isFind)|\(locale.identifier)|\(catalogStamp)|\(poses)|\(routines)"
    }

    func prepareYogaLibrary() async {
        guard isFind, let baseCatalog = yogaCatalog else { return }
        let poseValues = customYogaPoses.map(\.yogaPose)
        let routineInputs = customYogaRoutines.map { YogaCustomRoutineInput($0) }
        let localeID = locale.identifier
        let prepared = await Task.detached(priority: .userInitiated) {
            YogaLibraryPresentation(catalog: baseCatalog,
                                    customPoses: poseValues,
                                    customRoutines: routineInputs,
                                    localeIdentifier: localeID)
        }.value
        guard !Task.isCancelled else { return }
        yogaPrepared = prepared
    }

    var findYogaPoses: [YogaPose] {
        guard let prepared = yogaPrepared else { return [] }
        return prepared.poseIndex.poses(matching: query)
    }

    var findYogaRoutinePlans: [YogaRoutinePlan] {
        guard let prepared = yogaPrepared else { return [] }
        return prepared.filteredBuiltInPlans(matching: query)
    }

    var findCustomYogaPlans: [FindYogaPlanRow] {
        guard let prepared = yogaPrepared else { return [] }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return customYogaRoutines.compactMap { routine in
            guard trimmed.isEmpty || routine.name.localizedCaseInsensitiveContains(trimmed),
                  let plan = prepared.customPlan(for: routine.id)
            else { return nil }
            return FindYogaPlanRow(routine: routine, plan: plan)
        }
    }

    @ViewBuilder
    var yogaPosesListContent: some View {
        if let prepared = yogaPrepared {
            let poses = prepared.poseIndex.poses(matching: query)
            let photoPoses = poses.filter { $0.media != nil }
            if let countText = RedesignFindPresenter.poseCountText(
                prepared.catalog.poses.count) {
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
                if !photoPoses.isEmpty {
                    HStack {
                        Spacer(minLength: 0)
                        ExpandAllControl(
                            allExpanded: yogaPoseExpansion.isAllExpanded(photoPoses.map(\.id)),
                            identifier: "find.yogaPose.toggleAll",
                            onToggle: toggleAllYogaPoses)
                    }
                    .listRowInsets(EdgeInsets(top: 1, leading: 16,
                                              bottom: 2, trailing: 16))
                    .listRowBackground(Color.clear)
                }
            }

            if poses.isEmpty {
                Section {
                    ContentUnavailableView.search(text: query)
                }
            } else {
                Section {
                    ForEach(poses) { pose in
                        YogaPoseBrowserRow(
                            pose: pose,
                            text: pose.text(for: locale.identifier),
                            isExpanded: yogaPoseExpansion.isExpanded(pose.id),
                            identifierPrefix: "find.yogaPose",
                            onSelect: nil,
                            onToggle: {
                                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                                    yogaPoseExpansion.toggle(pose.id)
                                }
                            },
                            onInfo: { yogaPoseInfo = pose })
                    }
                } header: {
                    Text("Poses")
                }
            }
        } else {
            yogaCatalogStatusSection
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
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            if allYogaPosesExpanded {
                yogaPoseExpansion.collapseAll()
            } else {
                yogaPoseExpansion.expandAll(findYogaPhotoPoses.map(\.id))
            }
        }
    }

    @ViewBuilder
    var yogaRoutinesListContent: some View {
        if let catalog = activeYogaCatalog, let prepared = yogaPrepared {
            let customPlans = findCustomYogaPlans
            let routinePlans = prepared.filteredBuiltInPlans(matching: query)
            Section {
                Button {
                    yogaEditor = .new
                } label: {
                    Label("New Yoga Routine", systemImage: "plus.circle.fill")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .accessibilityIdentifier("find.yogaRoutine.new")
            }

            if customPlans.isEmpty && routinePlans.isEmpty {
                Section {
                    ContentUnavailableView.search(text: query)
                }
            } else {
                if !customPlans.isEmpty {
                    Section("My yoga routines") {
                        ForEach(customPlans) { row in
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

                if !routinePlans.isEmpty {
                    Section("Yoga routines") {
                        ForEach(routinePlans) { plan in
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
