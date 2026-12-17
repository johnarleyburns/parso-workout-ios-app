import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch-first list of the pinned fydb++ routines. The catalog is read-only and
/// identical to the phone; the Watch renders text only.
struct WatchYogaHomeView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var context
    @State private var plans: [YogaRoutinePlan] = []
    @State private var customPlans: [YogaRoutinePlan] = []
    @State private var loaded = false
    @State private var isLoading = true

    var body: some View {
        List {
            if isLoading {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Loading...")
                        .font(WatchType.caption)
                        .foregroundStyle(WatchTone.secondary)
                }
                .frame(minHeight: 44)
            } else if loaded {
                if !customPlans.isEmpty {
                    Section("Custom Routines") {
                        ForEach(customPlans) { plan in routineRow(plan) }
                    }
                }
                Section("Routines") {
                    ForEach(plans) { plan in routineRow(plan) }
                }
            } else {
                Button("Try Again") { Task { await load() } }
                    .buttonStyle(WatchPillStyle(kind: .secondary))
            }
        }
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("Yoga")
        .task(id: locale.identifier) { await load() }
        .accessibilityIdentifier("watch.yoga.home")
    }


    private func routineRow(_ plan: YogaRoutinePlan) -> some View {
        NavigationLink {
            WatchYogaRoutineDetailView(plan: plan)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(plan.title)
                    .font(WatchType.bodySemibold)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(plan.plannedDurationSeconds / 60) min")
                    .font(WatchType.caption)
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("watch.yoga.routine.\(plan.id)")
    }

    private func load() async {
        isLoading = true
        let localeID = locale.identifier
        // The actor decodes the bundled catalog off the main actor, and plan
        // expansion happens there too so body evaluation only renders values.
        // Custom routine rows come from SwiftData, whose store boundary stays
        // on the main actor; their small payload is expanded here afterward.
        let result: (catalog: YogaCatalog, builtIn: [YogaRoutinePlan])? = await Task.detached(priority: .userInitiated) {
            guard let catalog = try? await YogaCatalogCache.shared.catalog() else { return nil }
            let builtIn = YogaRoutinePlanBuilder.plans(catalog: catalog, locale: localeID)
            return (catalog, builtIn)
        }.value
        guard !Task.isCancelled else { return }
        if let result {
            let custom = ((try? CustomYogaRoutineStore.all(in: context)) ?? []).compactMap { routine in
                try? CustomYogaRoutineStore.plan(for: routine, catalog: result.catalog)
            }
            plans = result.builtIn
            customPlans = custom
            loaded = true
        } else {
            loaded = false
        }
        isLoading = false
    }
}
