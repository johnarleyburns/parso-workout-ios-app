import Foundation

/// One resolved template-mask asset in a coverage drawing. The asset name is
/// precomputed so the view body never re-filters groups or builds asset names
/// while drawing.
public struct MuscleCoverageMask: Equatable, Sendable, Identifiable {
    public let group: MuscleGroup
    public let assetName: String

    public var id: String { assetName }

    public init(group: MuscleGroup, assetName: String) {
        self.group = group
        self.assetName = assetName
    }
}

/// Resolved, ordered masks for one anatomy panel.
public struct MuscleCoveragePanelPlan: Equatable, Sendable {
    public let panel: MuscleMapPanel
    public let directMasks: [MuscleCoverageMask]
    public let supportingMasks: [MuscleCoverageMask]
    public let nonTrainingAssetName: String

    public init(panel: MuscleMapPanel,
                directMasks: [MuscleCoverageMask],
                supportingMasks: [MuscleCoverageMask],
                nonTrainingAssetName: String) {
        self.panel = panel
        self.directMasks = directMasks
        self.supportingMasks = supportingMasks
        self.nonTrainingAssetName = nonTrainingAssetName
    }
}

/// Pure anatomy resolution shared by the coverage diagram. Primary wins over
/// supporting: a group present in both sets is drawn and labelled only once.
public struct MuscleCoveragePlan: Equatable, Sendable {
    public let directGroups: [MuscleGroup]
    public let supportingGroups: [MuscleGroup]
    public let front: MuscleCoveragePanelPlan
    public let back: MuscleCoveragePanelPlan

    public var hasCoverage: Bool {
        !directGroups.isEmpty || !supportingGroups.isEmpty
    }

    public init(direct: Set<MuscleGroup>, indirect: Set<MuscleGroup>) {
        let orderedDirect = MuscleGroup.canonicalOrder.filter(direct.contains)
        let orderedSupporting = MuscleGroup.canonicalOrder.filter {
            indirect.contains($0) && !direct.contains($0)
        }
        directGroups = orderedDirect
        supportingGroups = orderedSupporting
        front = Self.panel(.front, direct: orderedDirect, supporting: orderedSupporting)
        back = Self.panel(.back, direct: orderedDirect, supporting: orderedSupporting)
    }

    private static func panel(_ panel: MuscleMapPanel,
                              direct: [MuscleGroup],
                              supporting: [MuscleGroup]) -> MuscleCoveragePanelPlan {
        MuscleCoveragePanelPlan(
            panel: panel,
            directMasks: direct.map {
                MuscleCoverageMask(group: $0,
                                   assetName: MuscleMapLayout.maskAssetName(for: $0, panel: panel))
            },
            supportingMasks: supporting.map {
                MuscleCoverageMask(group: $0,
                                   assetName: MuscleMapLayout.maskAssetName(for: $0, panel: panel))
            },
            nonTrainingAssetName: MuscleMapLayout.nonTrainingMaskAssetName(for: panel))
    }
}
