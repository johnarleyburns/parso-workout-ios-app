import Foundation
#if canImport(SwiftData)
import SwiftData
#endif

/// What an import did, so it can be shown and undone.
public struct ActivityImportResult: Codable, Equatable, Sendable {
    public var addedIDs: [UUID] = []
    /// Workouts that were already here and gained a route or heart rate.
    public var completed = 0
    public var alreadyHere = 0
    public var skippedOther = 0
    public var unreadable: [String] = []
    public var finishedAt: Date?
    public init() {}
}

#if canImport(SwiftData)
/// Saves imported activities next to what is already here. Used on one thread
/// with its own context.
public final class ActivityImportSession {
    private let context: ModelContext
    private let profile: CardioIntensityProfile?
    private var knownIDs: Set<UUID> = []
    /// Existing workouts by day, to find the same outing quickly.
    private var byDay: [Int: [CardioWorkout]] = [:]
    public private(set) var result = ActivityImportResult()
    private var unsaved = 0

    public init(context: ModelContext, profile: CardioIntensityProfile?) throws {
        self.context = context
        self.profile = profile
        for row in try context.fetch(FetchDescriptor<CardioWorkout>()) {
            // A deleted copy still counts: importing again must not bring it back.
            knownIDs.insert(row.id)
            if row.deletedAt == nil { byDay[Self.day(row.start), default: []].append(row) }
        }
    }

    private static func day(_ date: Date) -> Int { Int(date.timeIntervalSince1970 / 86_400) }

    public func add(_ activity: ExportCardio) throws {
        guard let end = activity.end, end > activity.start else { return }
        guard !knownIDs.contains(activity.id) else { result.alreadyHere += 1; return }
        let type = CardioType(rawValue: activity.type) ?? .other
        let day = Self.day(activity.start)
        let twin = (day - 1...day + 1).lazy.flatMap { self.byDay[$0] ?? [] }.first {
            ActivityMatch.isSame(type: $0.typeValue, start: $0.start, end: $0.end ?? $0.start,
                                 otherType: type, otherStart: activity.start, otherEnd: end)
        }
        if let twin {
            if complete(twin, with: activity) { result.completed += 1; unsaved += 1 } else { result.alreadyHere += 1 }
        } else {
            let row = insert(activity, type: type, end: end)
            byDay[day, default: []].append(row)
            knownIDs.insert(activity.id)
            result.addedIDs.append(activity.id)
            unsaved += 1
        }
        if unsaved >= 40 { try save() }
    }

    public func skip(other count: Int) { result.skippedOther += count }
    public func fail(_ name: String) { result.unreadable.append(name) }

    public func finish() throws -> ActivityImportResult {
        try save()
        result.finishedAt = Date()
        return result
    }

    private func save() throws {
        try context.save()
        unsaved = 0
    }

    private func insert(_ activity: ExportCardio, type: CardioType, end: Date) -> CardioWorkout {
        let row = CardioWorkout(id: activity.id, type: type, start: activity.start, end: end,
                                distance: activity.distanceMeters, activeEnergy: activity.activeEnergyKcal,
                                avgHeartRate: activity.avgHeartRate, maxHeartRate: activity.maxHeartRate,
                                isLogged: true, customTitle: activity.customTitle)
        row.recordOriginRaw = CardioRecordOrigin.manuallyLogged.rawValue
        row.activityDetailData = activity.activityDetailData ?? ""
        let archive = ActivityTrackArchive(activity)
        row.trackArchive = archive.encoded()
        let met = METEstimator.cardio(type: type, duration: row.movingDuration)
        row.standardMETMinutes = met.metMinutes
        row.standardMETValue = met.standardMET
        row.metBasisRaw = met.basis.rawValue
        row.metMethodRaw = met.method.rawValue
        if let profile, !archive.heartRate.isEmpty {
            let summary = CardioMinuteAccumulator.summarize(duration: row.movingDuration, samples: archive.heartRate, profile: profile)
            row.intensityProfile = profile
            row.intensitySummary = summary
            row.cardioAlgorithmVersion = summary.algorithmVersion
            row.trainingZonePolicy = CardioIntensityPolicy.trainingZonePolicy
        }
        context.insert(row)
        return row
    }

    /// Garmin sends workouts to Apple Health without their map. The file has it.
    private func complete(_ row: CardioWorkout, with activity: ExportCardio) -> Bool {
        var changed = false
        let route = row.routeFixes, heartRate = row.heartRatePoints
        let file = ActivityTrackArchive(activity)
        let addsRoute = route.count < 2 && file.route.count > 1
        let addsHeartRate = heartRate.isEmpty && !file.heartRate.isEmpty
        if addsRoute || addsHeartRate {
            // Rows win over the archive when read, so only the missing half is used.
            row.trackArchive = ActivityTrackArchive(route: addsRoute ? file.route : route,
                                                    heartRate: addsHeartRate ? file.heartRate : heartRate).encoded()
            changed = true
        }
        if row.distance == nil, let distance = activity.distanceMeters { row.distance = distance; changed = true }
        if row.avgHeartRate == nil, let average = activity.avgHeartRate { row.avgHeartRate = average; changed = true }
        if row.maxHeartRate == nil, let maximum = activity.maxHeartRate { row.maxHeartRate = maximum; changed = true }
        if addsRoute || row.activityDetailData.isEmpty, let data = activity.activityDetailData, data != row.activityDetailData {
            let gear = row.activityDetail.gearID
            var detail = CardioActivityDetail.decode(data)
            detail.gearID = gear
            row.activityDetail = detail
            changed = true
        }
        if changed { row.updatedAt = Date() }
        return changed
    }

    /// Takes back only what one import added.
    public static func undo(_ result: ActivityImportResult, in context: ModelContext) throws -> Int {
        let ids = Set(result.addedIDs)
        var removed = 0
        for row in try context.fetch(FetchDescriptor<CardioWorkout>()) where ids.contains(row.id) {
            context.delete(row)
            removed += 1
        }
        try context.save()
        return removed
    }
}
#endif
