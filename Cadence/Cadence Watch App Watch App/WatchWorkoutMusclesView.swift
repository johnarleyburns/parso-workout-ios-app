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

    init(title: String, primary: [MuscleGroup], supporting: [MuscleGroup],
         showsSupportingNames: Bool = false) {
        self.title = title
        self.primary = primary
        self.supporting = supporting
        self.showsSupportingNames = showsSupportingNames
    }

    init(model: WatchStrengthFlowModel) {
        var primary: [MuscleGroup] = []
        var supporting: [MuscleGroup] = []
        for item in model.exerciseList {
            let exercise = item.exercise
            let direct = exercise.directMuscles.isEmpty
                ? MuscleGroup.canonicalize(exercise.primaryMuscles.isEmpty ? exercise.muscleGroups : exercise.primaryMuscles)
                : exercise.directMuscles
            let indirect = exercise.indirectMuscles.isEmpty
                ? MuscleGroup.canonicalize(exercise.secondaryMuscles)
                : exercise.indirectMuscles
            for group in direct where !primary.contains(group) { primary.append(group) }
            for group in indirect where !supporting.contains(group) && !primary.contains(group) {
                supporting.append(group)
            }
        }
        self.title = "Planned"
        self.primary = MuscleGroup.canonicalOrder.filter { primary.contains($0) }
        self.supporting = MuscleGroup.canonicalOrder.filter {
            supporting.contains($0) && !primary.contains($0)
        }
        self.showsSupportingNames = false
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
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle(title)
        .accessibilityIdentifier("watchWorkoutMuscles")
        .sheet(isPresented: $showingAllGroups) {
            WatchMuscleGroupsBreakdownView(primary: primary, supporting: supporting)
        }
    }

    private var maps: some View {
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
            let height = min(proxy.size.height, proxy.size.width / ratio)
            let imageSize = CGSize(width: height * ratio, height: height)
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
        .frame(height: 150)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(panel == .front ? "Front" : "Back"))
        .accessibilityIdentifier("watchWorkoutMuscles.\(panel.rawValue)")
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
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

struct WatchMuscleGroupsBreakdownView: View {
    let primary: [MuscleGroup]
    let supporting: [MuscleGroup]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                groupCard(title: "Primary · \(primary.count)",
                          names: primary.map(\.displayName),
                          fill: WatchTone.accentSoft,
                          titleColor: WatchTone.accent)
                groupCard(title: "Supporting · \(supporting.count)",
                          names: supporting.map(\.displayName),
                          fill: WatchTone.cardioDeep,
                          titleColor: WatchTone.cardio)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("Planned")
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                WatchBackButton { dismiss() }
            }
        }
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
