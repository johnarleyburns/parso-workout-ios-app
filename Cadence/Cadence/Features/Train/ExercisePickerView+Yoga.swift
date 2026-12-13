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
              findContent == .poses || findContent == .yogaRoutines,
              yogaCatalog == nil else { return }
        yogaCatalogFailed = false
        do {
            yogaCatalog = try await YogaCatalogCache.shared.catalog()
        } catch {
            yogaCatalogFailed = true
        }
    }

    var findYogaPoses: [YogaPose] {
        guard let yogaCatalog else { return [] }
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
        guard let yogaCatalog else { return [] }
        let plans = YogaRoutinePlanBuilder.plans(catalog: yogaCatalog, locale: locale.identifier)
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return plans }
        return plans.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed)
                || $0.summary.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var findCustomYogaPlans: [FindYogaPlanRow] {
        guard let yogaCatalog else { return [] }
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
        if yogaCatalog == nil {
            yogaCatalogStatusSection
        } else if findYogaPoses.isEmpty {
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
                        })
                }
            } header: {
                Text("Poses")
            }
        }
    }

    @ViewBuilder
    var yogaRoutinesListContent: some View {
        if let catalog = yogaCatalog {
            if findCustomYogaPlans.isEmpty && findYogaRoutinePlans.isEmpty {
                Section {
                    ContentUnavailableView.search(text: query)
                }
            } else {
                if !findCustomYogaPlans.isEmpty {
                    Section("My Yoga Routines") {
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
                    Section("Yoga Routines") {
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
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("find.yoga.loading")
            }
        }
    }
}
