import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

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
/// muscles use the supporting blue. No set-count labels live on the artwork.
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
                    legendItem("Indirect", color: CadenceTheme.partner)
                }
                .font(CadenceType.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
            } else if !hasCoverage {
                Text("No mapped muscles")
                    .font(CadenceType.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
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
                            .foregroundStyle(CadenceTheme.partner)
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
                    .foregroundStyle(CadenceTheme.textSecondary)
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

private struct ExerciseMuscleBandWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 330
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// The expanded-card muscle band. Callers pass the selected exercise's
/// routineMuscleRoles.direct and routineMuscleRoles.indirect; the primary
/// roles win any displayed overlap. Front/back silhouettes sit on the leading
/// side and the Primary / Supporting legend on the trailing side; at
/// accessibility sizes (or narrow widths) the legend stacks underneath.
struct ExerciseMuscleCoverageMiniView: View {
    let direct: Set<MuscleGroup>
    let indirect: Set<MuscleGroup>

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var availableWidth: CGFloat = 330

    private var supporting: Set<MuscleGroup> { indirect.subtracting(direct) }
    private var layout: MuscleCoverageBandLayout {
        ExerciseCardLayoutPolicy.muscleBand(
            availableWidth: Double(availableWidth),
            isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
    }

    private var primaryNames: String {
        MuscleGroup.sorted(Array(direct)).map(\.displayName).joined(separator: " · ")
    }

    private var supportingNames: String {
        MuscleGroup.sorted(Array(supporting)).map(\.displayName).joined(separator: " · ")
    }

    var body: some View {
        Group {
            if layout.placesLegendBelow {
                VStack(alignment: .leading, spacing: 10) {
                    diagrams
                    legend
                }
            } else {
                HStack(alignment: .center, spacing: 14) {
                    diagrams
                        .frame(maxWidth: 176)
                    legend
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: CGFloat(layout.height), alignment: .leading)
        .background(CadenceTheme.raisedSurface,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        .background {
            GeometryReader { proxy in
                Color.clear.preference(key: ExerciseMuscleBandWidthKey.self, value: proxy.size.width)
            }
        }
        .onPreferenceChange(ExerciseMuscleBandWidthKey.self) { width in
            if width > 0, abs(width - availableWidth) > 0.5 { availableWidth = width }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier("exercise.muscleCoverage")
    }

    private var diagrams: some View {
        MuscleCoverageDiagram(direct: direct, indirect: supporting,
                              height: 96, showsLabels: true, showsLegend: false)
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Primary")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.muscleProductive)
                Text(verbatim: primaryNames.isEmpty ? "—" : primaryNames)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Supporting")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.partner)
                Text(verbatim: supportingNames.isEmpty ? "—" : supportingNames)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var accessibilityLabel: Text {
        let primary = primaryNames.isEmpty ? "—" : primaryNames
        let supporting = supportingNames.isEmpty ? "—" : supportingNames
        let primaryLabel = String(localized: "Primary")
        let supportingLabel = String(localized: "Supporting")
        return Text(verbatim: "\(primaryLabel): \(primary). \(supportingLabel): \(supporting)")
    }
}
