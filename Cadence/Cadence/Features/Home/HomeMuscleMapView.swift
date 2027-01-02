import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct HomeMuscleMapView: View {
    /// Already sorted for display. Callers either have a dashboard or a
    /// prepared weekly row list (Progress).
    let rows: [HomeDashboardState.VolumeRow]
    /// True until the coach snapshot and weekly activity projection have both
    /// landed; painting earlier would flash every muscle red (issue #195).
    var isLoading = false
    @Binding var selectedPanel: MuscleMapPanel
    let onSelect: (MuscleGroup) -> Void
    /// When set, the map is a fixed front or back illustration for a paired
    /// dashboard layout and the normal Front/Back/List tabs are hidden.
    var lockedPanel: MuscleMapPanel? = nil
    /// Compact surfaces (Progress) can render the same map at a smaller height.
    var displayHeight: CGFloat = 440
    /// The user's credited-sets target per muscle group. Labels and list bars
    /// scale with this; the heat palette keeps its fixed scientific bands.
    var setsPerMuscleGoal: Int = 12
    /// A caller drawing a shared legend can suppress the per-map one.
    var showsLegend = true

    init(dashboard: HomeDashboardState,
         volumeRows: [HomeDashboardState.VolumeRow]? = nil,
         isLoading: Bool = false,
         selectedPanel: Binding<MuscleMapPanel>,
         onSelect: @escaping (MuscleGroup) -> Void,
         lockedPanel: MuscleMapPanel? = nil,
         displayHeight: CGFloat = 440,
         setsPerMuscleGoal: Int = 12,
         showsLegend: Bool = true) {
        self.rows = HomeDashboardPresenter.sortedVolumeRows(volumeRows ?? dashboard.volume)
        self.isLoading = isLoading
        self._selectedPanel = selectedPanel
        self.onSelect = onSelect
        self.lockedPanel = lockedPanel
        self.displayHeight = displayHeight
        self.setsPerMuscleGoal = setsPerMuscleGoal
        self.showsLegend = showsLegend
    }

    init(rows: [HomeDashboardState.VolumeRow],
         isLoading: Bool = false,
         selectedPanel: Binding<MuscleMapPanel>,
         onSelect: @escaping (MuscleGroup) -> Void,
         lockedPanel: MuscleMapPanel? = nil,
         displayHeight: CGFloat = 440,
         setsPerMuscleGoal: Int = 12,
         showsLegend: Bool = true) {
        self.rows = HomeDashboardPresenter.sortedVolumeRows(rows)
        self.isLoading = isLoading
        self._selectedPanel = selectedPanel
        self.onSelect = onSelect
        self.lockedPanel = lockedPanel
        self.displayHeight = displayHeight
        self.setsPerMuscleGoal = setsPerMuscleGoal
        self.showsLegend = showsLegend
    }

    private enum MapMetrics {
        static let hitPointSize: CGFloat = 64
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if lockedPanel == nil {
                MuscleMapPanelTabs(selection: $selectedPanel)
                    .accessibilityIdentifier("home.week.muscleMap.picker")
            }

            if isLoading {
                loadingPlaceholder
            } else if selectedPanel == .list {
                muscleList
            } else {
                heatMap
            }

            if showsLegend {
                legend
            }
        }
        .accessibilityHint(lockedPanel == nil ? "Switch to List for all muscles" : "")
        .accessibilityIdentifier("home.week.sets.muscleMap")
    }

    private var loadingPlaceholder: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Loading this week's muscle coverage…")
                .font(CadenceType.caption).foregroundStyle(CadenceTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: displayHeight)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Loading this week's muscle coverage")
        .accessibilityIdentifier("home.week.muscleMap.loading")
    }

    private var heatMap: some View {
        let panel = lockedPanel ?? (selectedPanel == .front ? MuscleMapPanel.front : .back)
        let visibleGroups = Set(rows.map(\.group))
        let callouts = MuscleMapLayout.callouts(for: panel, visibleGroups: visibleGroups)
        let layers = MuscleMapLayout.colourLayers(for: panel, visibleGroups: visibleGroups)
        return GeometryReader { proxy in
            let imageSize = anatomyImageSize(in: proxy.size)
            let imageOrigin = CGPoint(x: (proxy.size.width - imageSize.width) / 2,
                                      y: (proxy.size.height - imageSize.height) / 2)
            ZStack {
                Image(panel == .front ? "MuscleMapFront" : "MuscleMapBack")
                    .resizable().scaledToFit()
                    .frame(width: imageSize.width, height: imageSize.height)
                    .allowsHitTesting(false)
                    .accessibilityLabel("\(panel == .front ? "Front" : "Back") muscle heat map")
                // Untracked muscle takes its nearest tracked group's colour (field report 2026-10-04).
                ForEach(layers) { layer in
                    muscleRegion(for: layer, panel: panel, imageSize: imageSize)
                        .position(x: imageOrigin.x + imageSize.width / 2,
                                  y: imageOrigin.y + imageSize.height / 2)
                }
                nonTrainingRegion(panel: panel, imageSize: imageSize)
                    .position(x: imageOrigin.x + imageSize.width / 2,
                              y: imageOrigin.y + imageSize.height / 2)
                ForEach(callouts) { callout in
                    heatButton(for: callout)
                        .position(x: imageOrigin.x + CGFloat(callout.anchorX) * imageSize.width,
                                  y: imageOrigin.y + CGFloat(callout.anchorY) * imageSize.height)
                        .zIndex(1)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        // Keep the artwork large enough that adjacent 44pt hit targets do not
        // stack on top of one another. The targets intentionally exceed
        // Apple's 44pt minimum because this map is used while moving.
        .frame(height: displayHeight)
        .padding(.horizontal, 8)
        .accessibilityElement(children: .contain)
    }

    private func anatomyImageSize(in container: CGSize) -> CGSize {
        let ratio = MuscleMapLayout.panelRatio
        let height = min(container.height, container.width / ratio)
        return CGSize(width: height * ratio, height: height)
    }

    private func muscleRegion(for layer: MuscleMapColourLayer, panel: MuscleMapPanel,
                              imageSize: CGSize) -> some View {
        let row = rows.first { $0.group == layer.colourGroup }
        let mask = Image(MuscleMapLayout.maskAssetName(for: layer.mask, panel: panel))
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: imageSize.width, height: imageSize.height)
            .foregroundStyle(CadenceTheme.muscleFill(for: row?.sets ?? 0))
            .allowsHitTesting(false)
            .accessibilityHidden(true)

        return mask
    }

    /// Non-training regions (head, hands, feet) are neutral, never a volume
    /// colour. The overlay is drawn after the muscle masks so the red anatomy
    /// fill beneath cannot leak through.
    private func nonTrainingRegion(panel: MuscleMapPanel,
                                   imageSize: CGSize) -> some View {
        Image(MuscleMapLayout.nonTrainingMaskAssetName(for: panel))
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: imageSize.width, height: imageSize.height)
            .foregroundStyle(CadenceTheme.muscleZero)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func heatButton(for callout: MuscleMapCallout) -> some View {
        let row = rows.first { $0.group == callout.group }
        let sets = row?.sets ?? 0
        return Button { onSelect(callout.group) } label: {
            Circle().fill(.clear)
                .frame(width: MapMetrics.hitPointSize, height: MapMetrics.hitPointSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(callout.group.displayName), \(WeeklySetProgress.formattedSets(sets)) of \(max(1, setsPerMuscleGoal)) sets")
        .accessibilityHint("Shows direct and indirect exercise history")
        .accessibilityIdentifier("home.week.muscle.\(callout.panel.rawValue).\(callout.group.rawValue)")
    }

    /// Plain rows, not a nested `List`: this lives inside Home's ScrollView, and
    /// a disabled second scroll container made the whole page stutter.
    private var muscleList: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 {
                    Divider()
                }
                Button { onSelect(row.group) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(row.displayName)
                            Spacer()
                            Text("\(WeeklySetProgress.formattedSets(row.sets))/\(max(1, setsPerMuscleGoal))")
                                .font(CadenceType.caption).foregroundStyle(CadenceTheme.textSecondary)
                        }
                        ProgressView(value: min(1, row.sets / Double(max(1, setsPerMuscleGoal))))
                            .tint(CadenceTheme.muscleFill(for: row.sets))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, 4)
                .accessibilityLabel("\(row.displayName), \(WeeklySetProgress.formattedSets(row.sets)) of \(max(1, setsPerMuscleGoal)) sets this week")
                .accessibilityIdentifier("home.week.muscleMap.list.\(row.group.rawValue)")
            }
        }
        .accessibilityIdentifier("home.week.muscleMap.list")
    }

    private var legend: some View {
        MuscleMapLegend(showsTapHint: lockedPanel == nil)
    }

}

/// Shared heat-ramp legend. Home, Progress and the full coverage list all use
/// it so the color meanings cannot drift between screens.
struct MuscleMapLegend: View {
    var showsTapHint = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                item("0", color: CadenceTheme.muscleZero)
                item("1–3", color: CadenceTheme.muscleBelow)
                item("4–7", color: CadenceTheme.muscleBuilding)
                item("8–12", color: CadenceTheme.muscleProductive)
                item("13+", color: CadenceTheme.muscleAbove)
            }
            .font(CadenceType.caption)
            .foregroundStyle(CadenceTheme.textSecondary)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Muscle coverage legend: neutral gray for zero sets, then a light-to-dark green ramp for 1 to 3, 4 to 7, 8 to 12, and 13 or more sets")
            if showsTapHint {
                Text("Tap a muscle to inspect its sets and exercises.")
                    .font(CadenceType.caption)
                    .foregroundStyle(CadenceTheme.textTertiary)
            }
        }
    }

    private func item(_ title: String, color: Color) -> some View {
        HStack(spacing: 3) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 12, height: 8)
            Text(title)
        }
    }
}

/// Replaces `Picker(.segmented)`: a native segmented control routes its title
/// text through `UISegmentedControl` appearance plumbing, which doesn't scale
/// with Dynamic Type the way `Text(...).font(CadenceType.bodySemibold)` does, so it drifted
/// out of sync with the "Muscle coverage" title at larger text sizes. This is
/// a real `Text` per option, so it scales identically.
private struct MuscleMapPanelTabs: View {
    @Binding var selection: MuscleMapPanel
    @Namespace private var highlight

    private func title(_ panel: MuscleMapPanel) -> String {
        switch panel {
        case .front: "Front"
        case .back: "Back"
        case .list: "List"
        }
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(MuscleMapPanel.allCases, id: \.self) { panel in
                Button {
                    selection = panel
                } label: {
                    Text(title(panel))
                        .font(CadenceType.bodySemibold)
                        .foregroundStyle(selection == panel ? Color.primary : CadenceTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background {
                            if selection == panel {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(.background)
                                    .matchedGeometryEffect(id: "selection", in: highlight)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.week.muscleMap.picker.\(panel.rawValue)")
                .accessibilityAddTraits(selection == panel ? .isSelected : [])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.quaternary))
        .animation(.default, value: selection)
    }
}
