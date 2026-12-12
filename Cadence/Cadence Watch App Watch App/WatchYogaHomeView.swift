import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch-first list of the pinned fydb++ routines. The catalog is read-only and
/// identical to the phone; the Watch renders text only.
struct WatchYogaHomeView: View {
    @Environment(\.locale) private var locale
    @State private var catalog: YogaCatalog?
    @State private var isLoading = true

    var body: some View {
        List {
            if isLoading {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Loading...")
                        .font(WatchType.caption)
                        .foregroundStyle(.secondary)
                }
            } else if let catalog {
                ForEach(YogaRoutinePlanBuilder.plans(catalog: catalog, locale: locale.identifier)) { plan in
                    NavigationLink {
                        WatchYogaRoutineDetailView(plan: plan)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(plan.title)
                                .font(WatchType.bodySemibold)
                                .lineLimit(2)
                            Text("\(plan.plannedDurationSeconds / 60) min")
                                .font(WatchType.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("watch.yoga.routine.\(plan.id)")
                }
            } else {
                Button("Try Again") { Task { await load() } }
            }
        }
        .navigationTitle("Yoga")
        .task { await load() }
        .accessibilityIdentifier("watch.yoga.home")
    }

    private func load() async {
        isLoading = true
        catalog = try? await YogaCatalogCache.shared.catalog()
        isLoading = false
    }
}
