import Foundation

/// Value snapshot of a saved custom Yoga routine, safe to hand to a detached
/// presentation builder. Reading the `@Model` row stays on the main actor.
public struct YogaCustomRoutineInput: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let name: String
    public let payloadData: Data
    public let payloadVersion: Int
    public let updatedAt: Date

    public init(id: UUID, name: String, payloadData: Data,
                payloadVersion: Int, updatedAt: Date) {
        self.id = id
        self.name = name
        self.payloadData = payloadData
        self.payloadVersion = payloadVersion
        self.updatedAt = updatedAt
    }

    /// Copies only value fields off a SwiftData row. Call on the main actor.
    @MainActor
    public init(_ routine: CustomYogaRoutine) {
        self.init(id: routine.id,
                  name: routine.name,
                  payloadData: routine.payloadData,
                  payloadVersion: routine.payloadVersion,
                  updatedAt: routine.updatedAt)
    }
}

/// Pre-sorted, pre-localized pose index. Filtering a search query is one cheap
/// pass over already prepared names instead of resolving every pose's locale
/// dictionary and re-sorting the catalog inside a SwiftUI body.
public struct YogaPoseSearchIndex: Sendable {
    public struct Entry: Sendable {
        public let pose: YogaPose
        public let displayName: String
        private let searchTerms: [String]

        init(pose: YogaPose, localeIdentifier: String?) {
            let name = pose.text(for: localeIdentifier).name
            self.pose = pose
            self.displayName = name
            self.searchTerms = [
                name,
                pose.englishName,
                pose.sanskritName,
                pose.category,
            ].map { $0.lowercased() }
        }

        func matches(_ needle: String) -> Bool {
            searchTerms.contains { $0.contains(needle) }
        }
    }

    public let entries: [Entry]

    public static let empty = YogaPoseSearchIndex(entries: [])

    public init(catalog: YogaCatalog, localeIdentifier: String? = nil) {
        let entries = catalog.poses.values
            .map { Entry(pose: $0, localeIdentifier: localeIdentifier) }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        self.entries = entries
    }

    private init(entries: [Entry]) {
        self.entries = entries
    }

    public func poses(matching query: String) -> [YogaPose] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return entries.map(\.pose) }
        let needle = trimmed.lowercased()
        return entries.lazy.filter { $0.matches(needle) }.map(\.pose)
    }
}

/// One resolved saved Yoga routine for list rendering.
public struct YogaCustomPlanEntry: Sendable, Identifiable {
    public let id: UUID
    public let name: String
    public let plan: YogaRoutinePlan

    public init(id: UUID, name: String, plan: YogaRoutinePlan) {
        self.id = id
        self.name = name
        self.plan = plan
    }
}

/// Everything the Yoga list surfaces derive from the bundled catalog plus the
/// owner's custom poses/routines. Build once off the main actor whenever those
/// inputs change; views then read cached values in their bodies.
public struct YogaLibraryPresentation: Sendable {
    public let catalog: YogaCatalog
    public let builtInPlans: [YogaRoutinePlan]
    public let customPlans: [YogaCustomPlanEntry]
    public let poseIndex: YogaPoseSearchIndex
    private let customPlanByID: [UUID: YogaRoutinePlan]

    public init(catalog: YogaCatalog,
                customPoses: [YogaPose] = [],
                customRoutines: [YogaCustomRoutineInput] = [],
                localeIdentifier: String? = nil) {
        let merged = catalog.adding(customPoses: customPoses)
        let builtIn = YogaRoutinePlanBuilder.plans(catalog: merged,
                                                   locale: localeIdentifier)
        var custom: [YogaCustomPlanEntry] = []
        var byID: [UUID: YogaRoutinePlan] = [:]
        custom.reserveCapacity(customRoutines.count)
        for input in customRoutines {
            guard let payload = try? CustomYogaRoutineCodec.decode(input.payloadData,
                                                                  version: input.payloadVersion)
            else { continue }
            let plan = CustomYogaRoutineFactory.plan(id: input.id,
                                                     payload: payload,
                                                     catalog: merged)
            custom.append(YogaCustomPlanEntry(id: input.id,
                                              name: payload.title.isEmpty ? input.name : payload.title,
                                              plan: plan))
            byID[input.id] = plan
        }
        self.catalog = merged
        self.builtInPlans = builtIn
        self.customPlans = custom
        self.poseIndex = YogaPoseSearchIndex(catalog: merged,
                                             localeIdentifier: localeIdentifier)
        self.customPlanByID = byID
    }

    /// Initializer for callers that already assembled the value-only plans.
    public init(catalog: YogaCatalog,
                builtInPlans: [YogaRoutinePlan],
                customPlans: [YogaCustomPlanEntry],
                localeIdentifier: String? = nil) {
        self.catalog = catalog
        self.builtInPlans = builtInPlans
        self.customPlans = customPlans
        self.poseIndex = YogaPoseSearchIndex(catalog: catalog,
                                             localeIdentifier: localeIdentifier)
        self.customPlanByID = Dictionary(customPlans.map { ($0.id, $0.plan) },
                                         uniquingKeysWith: { first, _ in first })
    }

    public func customPlan(for routineID: UUID) -> YogaRoutinePlan? {
        customPlanByID[routineID]
    }

    public func filteredBuiltInPlans(matching query: String) -> [YogaRoutinePlan] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return builtInPlans }
        return builtInPlans.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed)
                || $0.summary.localizedCaseInsensitiveContains(trimmed)
        }
    }
}
