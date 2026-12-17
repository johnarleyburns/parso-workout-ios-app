import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 067 — Yoga library: saved flows and built-in
/// routines with photos, then individual asanas and the full pose browser.
struct WatchYogaHomeView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var context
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
            VStack(alignment: .leading, spacing: 6) {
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
                        routineLink(plan, subtitle: String(localized: "\(durationMinutes(plan)) min · \(String(localized: "Saved"))"))
                    }
                    ForEach(plans) { plan in
                        routineLink(plan, subtitle: String(localized: "\(durationMinutes(plan)) min"))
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
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("watch.yoga.pose.\(pose.id)")
                        }
                        NavigationLink {
                            WatchYogaPoseBrowserView(poses: allPoses)
                        } label: {
                            WatchTitleSubtitleCard(title: "All poses", showsChevron: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("watch.yoga.allPoses")
                    }
                } else {
                    Button("Try Again") { Task { await load() } }
                        .buttonStyle(WatchPillStyle(kind: .secondary))
                }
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
            HStack(spacing: 8) {
                WatchYogaMediaView(media: plan.coverMedia, cornerRadius: 10)
                    .frame(width: 62, height: 44)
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
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("watch.yoga.routine.\(plan.id)")
    }

    private func poseRow(_ pose: YogaPose) -> some View {
        HStack(spacing: 8) {
            WatchYogaMediaView(media: pose.media, cornerRadius: 8)
                .frame(width: 52, height: 44)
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
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
        .contentShape(Rectangle())
    }

    private func durationMinutes(_ plan: YogaRoutinePlan) -> Int {
        max(1, Int((Double(plan.plannedDurationSeconds) / 60).rounded(.up)))
    }

    private func load() async {
        isLoading = true
        let localeID = locale.identifier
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
            plans = previewPlans ?? result.builtIn
            customPlans = previewCustomPlans ?? custom
            let featuredIDs = ["mountain", "downward-facing-dog"]
            var picks = featuredIDs.compactMap { result.catalog.poses[$0] }
            let remaining = result.catalog.poses.values
                .filter { pose in !picks.contains(where: { $0.id == pose.id }) }
                .sorted { $0.englishName < $1.englishName }
            if picks.count < 2 {
                picks.append(contentsOf: remaining.prefix(2 - picks.count))
            }
            featuredPoses = picks
            allPoses = picks + remaining.filter { pose in !picks.contains(where: { $0.id == pose.id }) }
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

    private var visiblePoses: [YogaPose] {
        showAll ? poses : Array(poses.prefix(2))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(visiblePoses, id: \.id) { pose in
                    NavigationLink {
                        WatchYogaPoseGuideView(pose: pose)
                    } label: {
                        HStack(spacing: 8) {
                            WatchYogaMediaView(media: pose.media, cornerRadius: 8)
                                .frame(width: 52, height: 44)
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
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if !showAll {
                    Button {
                        WatchHaptics.tap()
                        showAll = true
                    } label: {
                        WatchTitleSubtitleCard(title: "All poses", showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("watch.yoga.poseBrowser.all")
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Asanas")
        .accessibilityIdentifier("watch.yoga.poseBrowser")
    }
}
