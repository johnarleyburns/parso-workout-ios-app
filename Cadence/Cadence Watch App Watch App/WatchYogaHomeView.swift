import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 067 — Yoga library: saved flows and built-in
/// routines, then individual asanas and the full pose browser.
struct WatchYogaHomeView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var plans: [YogaRoutinePlan] = []
    @State private var customPlans: [YogaRoutinePlan] = []
    @State private var featuredPoses: [YogaPose] = []
    @State private var allPoses: [YogaPose] = []
    @State private var loaded = false
    @State private var isLoading = true
    var previewCustomPlans: [YogaRoutinePlan]? = nil
    var previewPlans: [YogaRoutinePlan]? = nil

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 6) {
                if isLoading {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Loading...")
                            .watchCaption()
                            .foregroundStyle(WatchTone.secondary)
                    }
                    .frame(minHeight: 44)
                } else if loaded {
                    ForEach(customPlans) { plan in
                        routineLink(plan, subtitle: String(localized: "\(plan.durationMinutes) min · \(String(localized: "Saved"))"))
                    }
                    ForEach(plans) { plan in
                        routineLink(plan, subtitle: String(localized: "\(plan.durationMinutes) min"))
                    }
                    if !featuredPoses.isEmpty {
                        Text("Asanas")
                            .watchCaptionSemibold()
                            .foregroundStyle(WatchTone.secondary)
                            .padding(.top, 2)
                        ForEach(featuredPoses, id: \.id) { pose in
                            NavigationLink {
                                WatchYogaPoseGuideView(pose: pose)
                            } label: {
                                poseRow(pose)
                            }
                            .buttonStyle(.watchTap)
                            .accessibilityIdentifier("watch.yoga.pose.\(pose.id)")
                        }
                        NavigationLink {
                            WatchYogaPoseBrowserView(poses: allPoses)
                        } label: {
                            WatchTitleSubtitleCard(title: String(localized: "All poses"), showsChevron: true)
                        }
                        .buttonStyle(.watchTap)
                        .accessibilityIdentifier("watch.yoga.allPoses")
                    }
                } else {
                    Button("Try Again") { Task { await load() } }
                        .buttonStyle(WatchPillStyle(kind: .secondary))
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchYogaHome.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Yoga")
        .task(id: locale.identifier) { await load() }
        .accessibilityIdentifier("watch.yoga.home")
    }

    private func routineLink(_ plan: YogaRoutinePlan, subtitle: String) -> some View {
        NavigationLink {
            WatchYogaRoutineDetailView(plan: plan)
        } label: {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(plan.title)
                        .watchBodySemibold()
                        .foregroundStyle(WatchTone.primary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.secondary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
            .contentShape(Rectangle())
        }
        .buttonStyle(.watchTap)
        .accessibilityIdentifier("watch.yoga.routine.\(plan.id)")
    }

    private func poseRow(_ pose: YogaPose) -> some View {
        HStack(alignment: .top, spacing: 8) {
            WatchYogaScaledThumbnail(media: pose.media)
            VStack(alignment: .leading, spacing: 1) {
                Text(pose.text(for: locale.identifier).name)
                    .watchBodySemibold()
                    .foregroundStyle(WatchTone.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(pose.sanskritName)
                    .watchCaption()
                    .foregroundStyle(WatchTone.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
        .contentShape(Rectangle())
    }

    private func load() async {
        isLoading = true
        let localeID = locale.identifier
        let container = context.container
        let previewPlansValue = previewPlans
        let previewCustomPlansValue = previewCustomPlans
        if let previewPlansValue, let previewCustomPlansValue {
            plans = previewPlansValue
            customPlans = previewCustomPlansValue
            loaded = true
            isLoading = false
            return
        }
        // Decode the catalog, saved routines, and pose ordering off-main;
        // only Sendable value arrays return to the scrolling view.
        let result: (builtIn: [YogaRoutinePlan], custom: [YogaRoutinePlan],
                     featured: [YogaPose], all: [YogaPose])? = await Task.detached(priority: .userInitiated) {
            guard let catalog = try? await YogaCatalogCache.shared.catalog() else { return nil }
            let builtIn = previewPlansValue
                ?? YogaRoutinePlanBuilder.plans(catalog: catalog, locale: localeID)
            let custom: [YogaRoutinePlan]
            if let previewCustomPlansValue {
                custom = previewCustomPlansValue
            } else {
                let background = ModelContext(container)
                let routines = (try? background.fetch(FetchDescriptor<CustomYogaRoutine>(
                    predicate: #Predicate { $0.deletedAt == nil },
                    sortBy: [SortDescriptor(\CustomYogaRoutine.name)]))) ?? []
                custom = routines.compactMap { routine in
                    guard let payload = try? routine.decodedPayload() else { return nil }
                    return CustomYogaRoutineFactory.plan(id: routine.id,
                                                         payload: payload,
                                                         catalog: catalog)
                }
            }
            let featuredIDs = ["mountain", "downward-facing-dog"]
            var picks = featuredIDs.compactMap { catalog.poses[$0] }
            let remaining = catalog.poses.values
                .filter { pose in !picks.contains(where: { $0.id == pose.id }) }
                .sorted { $0.englishName < $1.englishName }
            if picks.count < 2 {
                picks.append(contentsOf: remaining.prefix(2 - picks.count))
            }
            let featured = picks
            let all = picks + remaining.filter { pose in !picks.contains(where: { $0.id == pose.id }) }
            return (builtIn: builtIn, custom: custom, featured: featured, all: all)
        }.value
        guard !Task.isCancelled else { return }
        if let result {
            plans = result.builtIn
            customPlans = result.custom
            featuredPoses = result.featured
            allPoses = result.all
            loaded = true
        } else {
            loaded = false
        }
        isLoading = false
    }
}

/// Screen 115 — pose browser by photo and name, with an All poses reveal.
struct WatchYogaPoseBrowserView: View {
    let poses: [YogaPose]
    @State private var showAll = false
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss

    private var visiblePoses: [YogaPose] {
        showAll ? poses : Array(poses.prefix(2))
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 6) {
                ForEach(visiblePoses, id: \.id) { pose in
                    NavigationLink {
                        WatchYogaPoseGuideView(pose: pose)
                    } label: {
                        HStack(alignment: .top, spacing: 8) {
                            WatchYogaScaledThumbnail(media: pose.media)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(pose.text(for: locale.identifier).name)
                                    .watchBodySemibold()
                                    .foregroundStyle(WatchTone.primary)
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(pose.sanskritName)
                                    .watchCaption()
                                    .foregroundStyle(WatchTone.secondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.watchTap)
                }
                if !showAll {
                    Button {
                        WatchHaptics.tap()
                        showAll = true
                    } label: {
                        WatchTitleSubtitleCard(title: String(localized: "All poses"), showsChevron: true)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watch.yoga.poseBrowser.all")
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchYogaPoseBrowser.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Asanas")
        .accessibilityIdentifier("watch.yoga.poseBrowser")
    }
}
