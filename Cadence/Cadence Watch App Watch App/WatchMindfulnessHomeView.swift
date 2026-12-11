import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch-first list of the pinned fydb++ routines. The catalog is read-only and
/// identical to the phone; the Watch renders text only.
struct WatchMindfulnessHomeView: View {
    @Environment(\.locale) private var locale
    @State private var catalog: YogaCatalog?
    @State private var isLoading = true

    var body: some View {
        List {
            if isLoading {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Loading...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else if let catalog {
                ForEach(YogaRoutinePlanBuilder.plans(catalog: catalog, locale: locale.identifier)) { plan in
                    NavigationLink {
                        WatchYogaRoutineDetailView(plan: plan, catalog: catalog)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(plan.title)
                                .font(.footnote.weight(.semibold))
                                .lineLimit(2)
                            Text("\(plan.plannedDurationSeconds / 60) min")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("watch.mindfulness.routine.\(plan.id)")
                }
            } else {
                Button("Try Again") { Task { await load() } }
            }
        }
        .navigationTitle("Mindfulness")
        .task { await load() }
        .accessibilityIdentifier("watch.mindfulness.home")
    }

    private func load() async {
        isLoading = true
        catalog = try? await YogaCatalogCache.shared.catalog()
        isLoading = false
    }
}
