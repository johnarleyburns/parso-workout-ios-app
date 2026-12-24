import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// A finished yoga session opened again, with the same chrome as the strength
/// and cardio summaries.
struct YogaHistorySummaryView: View {
    let sessionID: UUID

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Query private var sessions: [MindfulnessSession]
    @State private var plan: YogaRoutinePlan?

    init(sessionID: UUID) {
        self.sessionID = sessionID
        _sessions = Query(filter: #Predicate<MindfulnessSession> { $0.id == sessionID })
    }

    var body: some View {
        Group {
            if let session = sessions.first {
                YogaSessionSummaryView(session: session, plan: plan)
                    .task { await loadPlan(for: session) }
            } else {
                MissingWorkoutRouteView()
            }
        }
        .navigationTitle("Summary")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                CadenceToolbarIconButton(
                    systemImage: "chevron.backward",
                    label: "Back",
                    accessibilityIdentifier: "summary.back") {
                        dismiss()
                    }
            }
        }
    }

    /// The saved numbers show at once; the pose list joins when the pose
    /// library is ready, and is left out if the routine no longer exists.
    private func loadPlan(for session: MindfulnessSession) async {
        guard plan == nil, let catalog = try? await YogaCatalogCache.shared.catalog() else { return }
        let custom = ((try? context.fetch(FetchDescriptor<CustomYogaRoutine>())) ?? [])
            .compactMap { try? CustomYogaRoutineStore.plan(for: $0, catalog: catalog) }
        plan = RedesignYogaPresenter.plan(for: session, catalog: catalog,
                                          locale: locale.identifier, custom: custom)
    }
}
