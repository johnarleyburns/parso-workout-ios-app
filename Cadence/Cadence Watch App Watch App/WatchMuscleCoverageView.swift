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
    @State private var showingNumbers = true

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
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .center, spacing: 4) {
                    mapPanel(.front, sets: setsByGroup, hasCoverage: hasCoverage)
                    mapPanel(.back, sets: setsByGroup, hasCoverage: hasCoverage)
                }
                .frame(height: 142)

                Button {
                    WatchHaptics.tap()
                    showingNumbers.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Text("Weekly sets")
                        Image(systemName: "chevron.right")
                    }
                    .watchBodyBold()
                    .foregroundStyle(WatchTone.accent)
                    .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watch.muscleGroups.weeklySets")

                if showingNumbers {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(MuscleGroup.canonicalOrder, id: \.self) { group in
                            let groupSets = setsByGroup[group] ?? 0
                            let groupGoal = goal(group, targets: targetsByGroup)
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(heatColor(groupSets, hasCoverage: hasCoverage))
                                    .frame(width: 7, height: 7)
                                Text(group.displayName)
                                    .watchBodySemibold()
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text(hasCoverage
                                     ? "\(formatted(groupSets))\(groupGoal.map { "/\($0)" } ?? "")"
                                     : "—")
                                    .watchBodySemiboldMonospaced()
                                    .foregroundStyle(WatchTone.secondary)
                            }
                            .frame(minHeight: 34)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(hasCoverage
                                                ? "\(group.displayName), \(formatted(groupSets))\(groupGoal.map { " of \($0)" } ?? "") sets this week"
                                                : "\(group.displayName), coverage not synced from iPhone")
                            if group != MuscleGroup.canonicalOrder.last {
                                Divider().opacity(0.35)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Muscles", showsBack: false)
        .accessibilityIdentifier("watch.muscleGroups")
    }

    private func mapPanel(_ panel: MuscleMapPanel, sets: [MuscleGroup: Double],
                          hasCoverage: Bool) -> some View {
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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(panel == .front ? "Front" : "Back"))
        .accessibilityIdentifier("watch.muscleGroups.\(panel.rawValue)")
    }

    private func heatScale(hasCoverage: Bool) -> some View {
        HStack(spacing: 8) {
            scaleKey("0", color: heatColor(0, hasCoverage: true))
            scaleKey("1–3", color: heatColor(1, hasCoverage: true))
            scaleKey("4–7", color: heatColor(4, hasCoverage: true))
            scaleKey("8+", color: heatColor(8, hasCoverage: true))
        }
        .opacity(hasCoverage ? 1 : 0.5)
        .accessibilityElement(children: .combine)
    }

    private func scaleKey(_ label: String, color: Color) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 7, height: 7).accessibilityHidden(true)
            Text(verbatim: label)
                .foregroundStyle(WatchTone.secondary)
        }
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
