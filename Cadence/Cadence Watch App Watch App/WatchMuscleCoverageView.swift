import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch muscle-coverage page (between This Week and My Workouts): front body,
/// then back body, then every muscle's weekly sets in one scroll. No tabs or
/// selectors — the whole list is visible by scrolling.
struct WatchMuscleCoverageView: View {
    let summary: WatchSync.WeekSummary?
    /// The page-style TabView builds all pages up front; skip the two anatomy
    /// maps and 20-row list until this page is visible on Today.
    var isActive: Bool = true

    private var sets: [MuscleGroup: Double] {
        guard let summary else { return [:] }
        return summary.muscleSets.reduce(into: [:]) { result, entry in
            if let group = MuscleGroup(rawValue: entry.key) {
                result[group] = entry.value
            }
        }
    }

    /// The phone publishes the user's credited-set goal per tracked group, so
    /// the Watch's denominator matches the Goals screen instead of always 12.
    private var targets: [MuscleGroup: Double] {
        guard let summary else { return [:] }
        return summary.muscleTargets.reduce(into: [:]) { result, entry in
            if let group = MuscleGroup(rawValue: entry.key) {
                result[group] = entry.value
            }
        }
    }

    private func goal(_ group: MuscleGroup, targets: [MuscleGroup: Double]) -> Int? {
        guard let target = targets[group], target > 0 else { return nil }
        return Int(target.rounded())
    }

    @ViewBuilder
    var body: some View {
        if isActive {
            content
        } else {
            Color.clear
        }
    }

    private var content: some View {
        // Decode the two dictionaries once per page build. They used to be
        // computed properties read several times per row and per anatomy layer.
        let setsByGroup = sets
        let targetsByGroup = targets
        let hasCoverage = hasCoverageData
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                heatMap(.front, title: "Front", sets: setsByGroup, hasCoverage: hasCoverage)
                heatMap(.back, title: "Back", sets: setsByGroup, hasCoverage: hasCoverage)

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(MuscleGroup.canonicalOrder, id: \.self) { group in
                        let groupSets = setsByGroup[group] ?? 0
                        let groupGoal = goal(group, targets: targetsByGroup)
                        HStack(spacing: 6) {
                            Circle()
                                .fill(heatColor(groupSets, hasCoverage: hasCoverage))
                                .frame(width: 7, height: 7)
                            Text(group.displayName)
                                .font(WatchType.caption)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Text(hasCoverage
                                 ? "\(formatted(groupSets))\(groupGoal.map { "/\($0)" } ?? "")"
                                 : "—")
                                .font(WatchType.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .frame(minHeight: 20)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(hasCoverage
                                            ? "\(group.displayName), \(formatted(groupSets))\(groupGoal.map { " of \($0)" } ?? "") sets this week"
                                            : "\(group.displayName), coverage not synced from iPhone")
                        if group != MuscleGroup.canonicalOrder.last {
                            Divider().opacity(0.35)
                        }
                    }
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("Muscle Groups")
        .accessibilityIdentifier("watch.muscleGroups")
    }

    private func heatMap(_ panel: MuscleMapPanel, title: LocalizedStringKey,
                         sets: [MuscleGroup: Double], hasCoverage: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(WatchType.captionBold)
                .foregroundStyle(.secondary)
            GeometryReader { proxy in
                let ratio = CGFloat(MuscleMapLayout.panelRatio)
                let height = min(proxy.size.height, proxy.size.width / ratio)
                let imageSize = CGSize(width: height * ratio, height: height)
                let layers = MuscleMapLayout.colourLayers(
                    for: panel,
                    visibleGroups: Set(MuscleGroup.canonicalOrder))
                ZStack {
                    Image(panel == .front ? "MuscleMapFront" : "MuscleMapBack")
                        .resizable()
                        .scaledToFit()
                        .frame(width: imageSize.width, height: imageSize.height)
                    ForEach(layers) { layer in
                        Image(MuscleMapLayout.maskAssetName(for: layer.mask, panel: panel))
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .frame(width: imageSize.width, height: imageSize.height)
                            .foregroundStyle(heatColor(sets[layer.colourGroup] ?? 0,
                                                       hasCoverage: hasCoverage))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(height: 142)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier("watch.muscleGroups.\(panel.rawValue)")
    }

    /// Until the phone publishes coverage the Watch has no idea which muscles
    /// are trained; painting every muscle red would claim "nothing trained".
    private var hasCoverageData: Bool {
        !(summary?.muscleSets.isEmpty ?? true)
    }

    private func heatColor(_ sets: Double, hasCoverage: Bool) -> Color {
        guard hasCoverage else { return WatchTone.surfaceRaised }
        guard sets.isFinite, sets > 0 else { return WatchWeekView.color(.red) }
        if sets < 4 { return WatchWeekView.color(.yellow) }
        if sets < 8 { return WatchWeekView.color(.lightGreen) }
        return WatchWeekView.color(.green)
    }

    private func formatted(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }
}
