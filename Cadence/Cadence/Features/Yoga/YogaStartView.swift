import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Yoga start (SPEC §4.12 `YogaStart`): hero for the featured/shown routine
/// with Start, then rows for Yoga routines, Voice cues, and Heart rate.
struct YogaStartView: View {
    let onFinish: () -> Void
    /// When set (for example from Easy options), the hero opens this gentle
    /// routine instead of the default featured catalog plan.
    var preferredPlanID: String? = nil

    @Environment(\.locale) private var locale
    @Query(filter: #Predicate<CustomYogaRoutine> { $0.deletedAt == nil },
           sort: \CustomYogaRoutine.name)
    private var customRoutines: [CustomYogaRoutine]
    @Query(filter: #Predicate<CustomYogaPose> { $0.deletedAt == nil },
           sort: \CustomYogaPose.name)
    private var customPoses: [CustomYogaPose]

    @Environment(AppSettings.self) private var settings
    @AppStorage("yoga.spokenCues") private var spokenCuesEnabled = true
    @State private var prepared: YogaLibraryPresentation?
    @State private var isLoading = true
    @State private var showingStart = false
    @State private var showingHR = false

    private var activeCatalog: YogaCatalog? {
        prepared?.catalog
    }

    private var featuredPlan: YogaRoutinePlan? {
        guard let prepared else { return nil }
        let plans = prepared.customPlans.map(\.plan) + prepared.builtInPlans
        if let preferredPlanID,
           let preferred = plans.first(where: { $0.id == preferredPlanID }) {
            return preferred
        }
        return RedesignYogaPresenter.featuredPlan(plans: plans, scheduledTitle: nil)
    }

    private var libraryInputKey: String {
        let poses = customPoses.map {
            "\($0.id.uuidString):\($0.updatedAt.timeIntervalSince1970):\($0.imageData?.count ?? 0)"
        }.joined(separator: ",")
        let routines = customRoutines.map {
            "\($0.id.uuidString):\($0.updatedAt.timeIntervalSince1970):\($0.payloadData.count):\($0.payloadVersion)"
        }.joined(separator: ",")
        return "\(locale.identifier)|\(poses)|\(routines)"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                topBar
                Text("Yoga")
                    .cadenceFont(.screenTitle)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("yogaStart.title")
                if isLoading && prepared == nil {
                    HStack(spacing: CadenceTheme.rowGap) {
                        ProgressView()
                        Text("Loading...")
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .accessibilityIdentifier("yoga.loading")
                } else if let plan = featuredPlan {
                    hero(plan)
                } else {
                    ContentUnavailableView {
                        Label("Try Again", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(verbatim: "The bundled yoga catalog could not be loaded.")
                    } actions: {
                        Button("Try Again") { Task { await load() } }
                    }
                }
                rowsCard
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .padding(.bottom, CadenceTheme.pageBottomInset)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(CadenceTheme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task(id: libraryInputKey) { await load() }
        .navigationDestination(isPresented: $showingStart) {
            if let plan = featuredPlan, let catalog = activeCatalog {
                YogaRoutinePlayerView(plan: plan, catalog: catalog, onFinish: onFinish)
            }
        }
        .sheet(isPresented: $showingHR) {
            HRConnectView(workoutType: nil, showsIntensityEstimate: false) { _, _ in
                showingHR = false
            }
        }
        .accessibilityIdentifier("yoga.start")
    }

    private var topBar: some View {
        HStack {
            CadenceCircleButton(systemImage: "chevron.down", label: "Close",
                                accessibilityIdentifier: "yoga.start.close") {
                onFinish()
            }
            Spacer(minLength: 0)
        }
    }

    private func hero(_ plan: YogaRoutinePlan) -> some View {
        RedesignHeroCard(
            title: plan.title,
            detail: String(localized: "\(plan.durationMinutes) min · \(plan.poseCount) poses"),
            rationale: plan.summary.isEmpty ? nil : plan.summary,
            tint: CadenceTheme.yoga,
            actionIdentifier: "yoga.start.go") {
                showingStart = true
            }
    }

    private var rowsCard: some View {
        RedesignGroupedCard {
            NavigationLink {
                YogaHomeView(onFinish: onFinish)
            } label: {
                rowContent(title: "Yoga routines", value: nil)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("yoga.start.routines")
            Divider().overlay(CadenceTheme.separator)
            RedesignValueRow(
                title: "Voice cues",
                value: spokenCuesEnabled ? String(localized: "On")
                                         : String(localized: "Off"),
                identifier: "yoga.start.voiceCues") {
                    spokenCuesEnabled.toggle()
                }
            Divider().overlay(CadenceTheme.separator)
            RedesignValueRow(
                title: "Heart rate",
                value: String(localized: "Connect"),
                identifier: "yoga.start.heartRate") {
                    showingHR = true
                }
        }
    }

    private func rowContent(title: LocalizedStringKey, value: String?) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .cadenceFont(.bodyMedium)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let value {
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

    private func load() async {
        let firstLoad = prepared == nil
        if firstLoad { isLoading = true }
        let poseValues = customPoses.map(\.yogaPose)
        let routineInputs = customRoutines.map { YogaCustomRoutineInput($0) }
        let localeID = locale.identifier
        let result = await Task.detached(priority: .userInitiated) { () -> YogaLibraryPresentation? in
            guard let base = try? await YogaCatalogCache.shared.catalog() else { return nil }
            return YogaLibraryPresentation(catalog: base,
                                           customPoses: poseValues,
                                           customRoutines: routineInputs,
                                           localeIdentifier: localeID)
        }.value
        guard !Task.isCancelled else { return }
        if let result {
            prepared = result
        } else if firstLoad {
            prepared = nil
        }
        isLoading = false
    }
}
