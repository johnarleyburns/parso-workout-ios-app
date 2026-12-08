import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch muscle-coverage page (between This Week and My Workouts): front body,
/// then back body, then every muscle's weekly sets in one scroll. No tabs or
/// selectors — the whole list is visible by scrolling.
struct WatchMuscleCoverageView: View {
    let summary: WatchSync.WeekSummary?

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

    private func goal(_ group: MuscleGroup) -> Int? {
        guard let target = targets[group], target > 0 else { return nil }
        return Int(target.rounded())
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                heatMap(.front, title: "Front")
                heatMap(.back, title: "Back")

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(MuscleGroup.canonicalOrder, id: \.self) { group in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(heatColor(sets: sets[group] ?? 0))
                                .frame(width: 7, height: 7)
                            Text(group.displayName)
                                .font(.caption2)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Text(hasCoverageData
                                 ? "\(formatted(sets[group] ?? 0))\(goal(group).map { "/\($0)" } ?? "")"
                                 : "—")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .frame(minHeight: 20)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(hasCoverageData
                                            ? "\(group.displayName), \(formatted(sets[group] ?? 0))\(goal(group).map { " of \($0)" } ?? "") sets this week"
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

    private func heatMap(_ panel: MuscleMapPanel, title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption.bold())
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
                            .foregroundStyle(heatColor(sets: sets[layer.colourGroup] ?? 0))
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

    private func heatColor(sets: Double) -> Color {
        guard hasCoverageData else { return WatchTone.surfaceRaised }
        guard sets.isFinite, sets > 0 else { return WatchWeekView.color(.red) }
        if sets < 4 { return WatchWeekView.color(.yellow) }
        if sets < 8 { return WatchWeekView.color(.lightGreen) }
        return WatchWeekView.color(.green)
    }

    private func formatted(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }
}
