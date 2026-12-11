import SwiftUI
import SwiftData
import CadenceCore

/// Yoga + mindfulness landing surface. Routines come from the pinned fydb++
/// JSON; completed sessions are local SwiftData rows.
struct MindfulnessHomeView: View {
    @Environment(\.locale) private var locale
    @Query(sort: \MindfulnessSession.start, order: .reverse)
    private var sessions: [MindfulnessSession]

    @State private var catalog: YogaCatalog?
    @State private var isLoading = true

    private var yogaSessions: [MindfulnessSession] {
        sessions.filter { $0.kind == .yoga }
    }

    var body: some View {
        List {
            if isLoading {
                Section {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Loading...")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityIdentifier("mindfulness.loading")
                }
            } else if let catalog {
                routinesSection(catalog)
                recentSection
            } else {
                Section {
                    ContentUnavailableView {
                        Label("Try Again", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(verbatim: "The bundled yoga catalog could not be loaded.")
                    } actions: {
                        Button("Try Again") { Task { await load() } }
                    }
                }
            }
        }
        .navigationTitle("Mindfulness")
        .task { await load() }
    }

    private func routinesSection(_ catalog: YogaCatalog) -> some View {
        Section("Routines") {
            ForEach(YogaRoutinePlanBuilder.plans(catalog: catalog, locale: locale.identifier)) { plan in
                NavigationLink {
                    YogaRoutineDetailView(plan: plan, catalog: catalog)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(plan.title)
                            .font(.headline)
                        Text(plan.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                        HStack(spacing: 6) {
                            Text(verbatim: "\(plan.plannedDurationSeconds / 60) min")
                            Text(verbatim: "·")
                            Text(YogaLevelLabel.localized(plan.level))
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
                .accessibilityIdentifier("mindfulness.routine.\(plan.id)")
            }
        }
    }

    @ViewBuilder
    private var recentSection: some View {
        Section("Recent") {
            if yogaSessions.isEmpty {
                Text("No sessions yet")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(yogaSessions.prefix(5)) { session in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(session.routineTitle ?? String(localized: "Yoga"))
                            .font(.subheadline.weight(.semibold))
                        HStack(spacing: 6) {
                            Text(session.start, style: .date)
                            Text(verbatim: "·")
                            Text(verbatim: "\(max(1, Int(session.practiceSeconds / 60))) min")
                            Text(verbatim: "·")
                            Text(verbatim: "\(session.completedSteps)/\(session.totalSteps)")
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func load() async {
        isLoading = true
        do {
            catalog = try await YogaCatalogCache.shared.catalog()
        } catch {
            catalog = nil
        }
        isLoading = false
    }
}
