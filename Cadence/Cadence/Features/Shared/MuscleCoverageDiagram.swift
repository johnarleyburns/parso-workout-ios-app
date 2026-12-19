import SwiftUI
import CadenceCore
import CadenceFeatures

/// Bounded per-screen cache of resolved coverage masks. The diagram reads a
/// value plan from here instead of repeatedly filtering canonical muscle
/// groups and composing asset names in the draw path.
@MainActor
final class MuscleCoveragePlanCache {
    static let shared = MuscleCoveragePlanCache()
    private var storage: [String: MuscleCoveragePlan] = [:]
    private var order: [String] = []
    private let capacity = 64

    func plan(direct: Set<MuscleGroup>, indirect: Set<MuscleGroup>) -> MuscleCoveragePlan {
        let key = direct.map(\.rawValue).sorted().joined(separator: ",")
            + "|" + indirect.map(\.rawValue).sorted().joined(separator: ",")
        if let cached = storage[key] { return cached }
        let resolved = MuscleCoveragePlan(direct: direct, indirect: indirect)
        if order.count >= capacity, let oldest = order.first {
            order.removeFirst()
            storage.removeValue(forKey: oldest)
        }
        storage[key] = resolved
        order.append(key)
        return resolved
    }
}

/// Compact front/back coverage drawing shared by exercise rows, routine detail,
/// and the workout summary. Direct muscles use the productive green; indirect
/// muscles use the building amber. No set-count labels live on the artwork.
struct MuscleCoverageDiagram: View {
    let direct: Set<MuscleGroup>
    let indirect: Set<MuscleGroup>
    var height: CGFloat = 150
    var showsLabels = true
    var showsLegend = true

    private var hasCoverage: Bool { !direct.isEmpty || !indirect.isEmpty }

    var body: some View {
        let plan = MuscleCoveragePlanCache.shared.plan(direct: direct, indirect: indirect)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                panel(plan.front)
                panel(plan.back)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityIdentifier("muscleCoverage.diagram")
            if showsLegend && hasCoverage {
                HStack(spacing: 14) {
                    legendItem("Direct", color: CadenceTheme.muscleProductive)
                    legendItem("Indirect", color: CadenceTheme.muscleBuilding)
                }
                .font(CadenceType.caption)
                .foregroundStyle(.secondary)
            } else if !hasCoverage {
                Text("No mapped muscles")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func panel(_ plan: MuscleCoveragePanelPlan) -> some View {
        let panel = plan.panel
        return VStack(spacing: 4) {
            GeometryReader { proxy in
                let size = proxy.size
                ZStack {
                    Image(panel == .front ? "MuscleMapFront" : "MuscleMapBack")
                        .resizable()
                        .scaledToFit()
                    ForEach(plan.directMasks) { mask in
                        maskImage(mask, size: size)
                            .foregroundStyle(CadenceTheme.muscleProductive)
                    }
                    ForEach(plan.supportingMasks) { mask in
                        maskImage(mask, size: size)
                            .foregroundStyle(CadenceTheme.muscleBuilding)
                            .opacity(0.9)
                    }
                    Image(plan.nonTrainingAssetName)
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(CadenceTheme.muscleZero)
                }
                .frame(width: size.width, height: size.height)
            }
            .aspectRatio(MuscleMapLayout.panelRatio, contentMode: .fit)
            if showsLabels {
                Text(panel == .front ? LocalizedStringKey("Front") : LocalizedStringKey("Back"))
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
    }

    private func maskImage(_ mask: MuscleCoverageMask, size: CGSize) -> some View {
        Image(mask.assetName)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size.width, height: size.height)
    }

    private func legendItem(_ title: LocalizedStringKey, color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title)
        }
    }

    private var accessibilityLabel: String {
        let directNames = MuscleGroup.sorted(Array(direct)).map(\.displayName).joined(separator: ", ")
        let indirectNames = MuscleGroup.sorted(Array(indirect)).map(\.displayName).joined(separator: ", ")
        var parts: [String] = []
        if !directNames.isEmpty {
            parts.append(String(localized: "Direct: \(directNames)"))
        }
        if !indirectNames.isEmpty {
            parts.append(String(localized: "Indirect: \(indirectNames)"))
        }
        return parts.isEmpty ? String(localized: "No mapped muscles") : parts.joined(separator: ". ")
    }
}

/// A small exercise-level summary used when a row expands. It keeps the diagram
/// close to the photo and never repeats the exercise's set counts.
struct ExerciseMuscleCoverageMiniView: View {
    let direct: Set<MuscleGroup>
    let indirect: Set<MuscleGroup>

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Muscle coverage")
                .font(CadenceType.captionSemibold)
                .foregroundStyle(.secondary)
            MuscleCoverageDiagram(direct: direct, indirect: indirect,
                                  height: 132, showsLabels: false)
        }
        .padding(.top, 2)
        .accessibilityIdentifier("exercise.muscleCoverage")
    }
}
