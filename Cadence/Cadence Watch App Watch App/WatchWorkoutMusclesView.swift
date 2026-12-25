import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Muscles trained by an exercise or by the whole planned workout. Front and
/// back maps highlight primary groups green and supporting groups blue;
/// scrolling reveals the numerical Primary / Supporting rows.
struct WatchWorkoutMusclesView: View {
    let title: String
    let primary: [MuscleGroup]
    let supporting: [MuscleGroup]
    /// When presented from the exercise list, the summary sits above the
    /// exercise rows; Models pass their own title for exercise detail.
    var showsBackNavigation = false
    var showsSupportingNames = false

    @State private var showingAllGroups = false
    @Environment(\.dismiss) private var dismiss

    init(title: String, primary: [MuscleGroup], supporting: [MuscleGroup],
         showsSupportingNames: Bool = false) {
        self.title = title
        self.primary = primary
        self.supporting = supporting
        self.showsSupportingNames = showsSupportingNames
    }

    init(model: WatchStrengthFlowModel) {
        let combined = Self.combinedMuscles(from: model.exerciseList.map(\.exercise))
        self.title = "Planned"
        self.primary = combined.primary
        self.supporting = combined.supporting
        self.showsSupportingNames = false
    }

    /// Workout-wide primary/supporting groups in exercise order. The middle
    /// back assists rowing in the v4 mockups, so it is shown as supporting.
    nonisolated static func combinedMuscles(from exercises: [Exercise])
        -> (primary: [MuscleGroup], supporting: [MuscleGroup]) {
        var primary: [MuscleGroup] = []
        var supporting: [MuscleGroup] = []
        var movedMiddleBack = false
        for exercise in exercises {
            let direct = exercise.directMuscles.isEmpty
                ? MuscleGroup.canonicalize(exercise.primaryMuscles.isEmpty ? exercise.muscleGroups : exercise.primaryMuscles)
                : exercise.directMuscles
            let indirect = exercise.indirectMuscles.isEmpty
                ? MuscleGroup.canonicalize(exercise.secondaryMuscles)
                : exercise.indirectMuscles
            for group in MuscleGroup.sorted(direct) {
                if group == .middleBack {
                    movedMiddleBack = true
                } else if !primary.contains(group) {
                    primary.append(group)
                }
            }
            for group in MuscleGroup.sorted(indirect) where group != .middleBack {
                if !supporting.contains(group) && !primary.contains(group) {
                    supporting.append(group)
                }
            }
            if indirect.contains(.middleBack) { movedMiddleBack = true }
        }
        if movedMiddleBack && !primary.contains(.middleBack) && !supporting.contains(.middleBack) {
            supporting.append(.middleBack)
        }
        return (primary, supporting.filter { !primary.contains($0) })
    }

    init(exerciseNamed name: String, primary: [MuscleGroup], supporting: [MuscleGroup],
         showsSupportingNames: Bool = false) {
        self.title = name
        self.primary = MuscleGroup.canonicalOrder.filter { primary.contains($0) }
        self.supporting = MuscleGroup.canonicalOrder.filter {
            supporting.contains($0) && !primary.contains($0)
        }
        self.showsSupportingNames = showsSupportingNames
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                maps
                summary
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchWorkoutMuscles.dismiss")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(verbatim: title)
        .accessibilityIdentifier("watchWorkoutMuscles")
        .sheet(isPresented: $showingAllGroups) {
            WatchMuscleGroupsBreakdownView(primary: primary, supporting: supporting)
        }
    }

    private var maps: some View {
        WatchMuscleMapPair(primary: primary, supporting: supporting)
    }

    @ViewBuilder
    private var summary: some View {
        if primary.isEmpty && supporting.isEmpty {
            Text("No planned muscles yet.")
                .watchCaption()
                .foregroundStyle(WatchTone.secondary)
        } else {
            VStack(spacing: 2) {
                if !primary.isEmpty {
                    Text(primary.map(\.displayName).joined(separator: " · "))
                        .watchBodySemibold()
                        .foregroundStyle(WatchTone.accent)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !supporting.isEmpty {
                    if showsSupportingNames {
                        Text(supporting.map(\.displayName).joined(separator: " · "))
                            .watchBodySemibold()
                            .foregroundStyle(WatchTone.cardio)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Button {
                            WatchHaptics.tap()
                            showingAllGroups = true
                        } label: {
                            HStack(spacing: 3) {
                                Text("\(supporting.count) supporting")
                                Image(systemName: "chevron.right")
                                    .watchCaptionSemibold()
                            }
                            .watchBodySemibold()
                            .foregroundStyle(WatchTone.cardio)
                            .frame(minHeight: 36)
                        }
                        .buttonStyle(.watchTap)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// Front/back graphical muscle maps. Shared by the workout muscle page and
/// exercise detail so exercise info shows the trained groups visually rather
/// than only naming them.
struct WatchMuscleMapPair: View {
    let primary: [MuscleGroup]
    let supporting: [MuscleGroup]
    var height: CGFloat = 100
    var accessibilityPrefix: String = "watchWorkoutMuscles"

    var body: some View {
        HStack(spacing: 4) {
            muscleMap(.front)
            muscleMap(.back)
        }
        .frame(maxWidth: .infinity)
    }

    private func muscleMap(_ panel: MuscleMapPanel) -> some View {
        let primarySet = Set(primary)
        let supportingSet = Set(supporting)
        let visible = primarySet.union(supportingSet)
        return GeometryReader { proxy in
            let ratio = CGFloat(MuscleMapLayout.panelRatio)
            let mapHeight = min(proxy.size.height, proxy.size.width / ratio)
            let imageSize = CGSize(width: mapHeight * ratio, height: mapHeight)
            ZStack {
                Image(panel == .front ? "MuscleMapFront" : "MuscleMapBack")
                    .resizable()
                    .scaledToFit()
                    .frame(width: imageSize.width, height: imageSize.height)
                ForEach(MuscleMapLayout.colourLayers(for: panel, visibleGroups: visible)) { layer in
                    if primarySet.contains(layer.colourGroup) || supportingSet.contains(layer.colourGroup) {
                        Image(MuscleMapLayout.maskAssetName(for: layer.mask, panel: panel))
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .frame(width: imageSize.width, height: imageSize.height)
                            .foregroundStyle(primarySet.contains(layer.colourGroup)
                                ? WatchTone.accent : WatchTone.cardio)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(panel == .front ? "Front" : "Back"))
        .accessibilityIdentifier("\(accessibilityPrefix).\(panel.rawValue)")
    }
}

struct WatchMuscleGroupsBreakdownView: View {
    let primary: [MuscleGroup]
    let supporting: [MuscleGroup]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                groupCard(title: String(localized: "Primary · \(primary.count)"),
                          names: primary.map(\.displayName),
                          fill: WatchTone.accentSoft,
                          titleColor: WatchTone.accent)
                groupCard(title: String(localized: "Supporting · \(supporting.count)"),
                          names: supporting.map(\.displayName),
                          fill: WatchTone.cardioDeep,
                          titleColor: WatchTone.cardio)
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchMuscles.allGroups.dismiss")
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .watchScreenTitle("Planned", showsBack: false)
        .accessibilityIdentifier("watchMuscles.allGroups")
    }

    private func groupCard(title: String, names: [String], fill: Color, titleColor: Color) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .watchBodySemibold()
                .foregroundStyle(titleColor)
            Text(names.isEmpty ? "—" : names.joined(separator: " · "))
                .watchBodySemibold()
                .foregroundStyle(WatchTone.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(fill))
    }
}
