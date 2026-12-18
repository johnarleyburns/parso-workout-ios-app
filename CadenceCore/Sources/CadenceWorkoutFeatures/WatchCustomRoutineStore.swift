import Foundation
#if canImport(SwiftData)
import SwiftData
#endif
import CadenceFeatures
import CadenceCore

#if canImport(SwiftData)
extension WatchSync.CustomRoutine {
    /// Stable ordering-independent fingerprint so an unchanged replay costs no writes.
    public static func fingerprint(_ routines: [WatchSync.CustomRoutine]) -> String {
        let rows = routines
            .map { "\($0.id.uuidString)|\($0.updatedAt.timeIntervalSince1970)|\($0.name)|\($0.payloadVersion)" }
            .sorted()
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in rows.joined(separator: "\n").utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return "\(routines.count)-\(String(hash, radix: 16))"
    }
}

/// Upserts phone-authored custom routines into the Watch store. Existing rows
/// that are not in the payload are preserved (nothing is deleted here).
public enum WatchCustomRoutineStore {
    @discardableResult
    public static func apply(_ incoming: [WatchSync.CustomRoutine],
                             in context: ModelContext) throws -> Int {
        guard !incoming.isEmpty else { return 0 }
        let existing = (try? context.fetch(FetchDescriptor<CustomRoutine>())) ?? []
        var byID: [UUID: CustomRoutine] = [:]
        for row in existing where byID[row.id] == nil { byID[row.id] = row }
        var changed = 0
        for row in incoming {
            // Validate the payload before touching the store; malformed rows are skipped.
            _ = try CustomRoutineCodec.decode(row.payloadData, version: row.payloadVersion)
            if let current = byID[row.id] {
                let same = current.name == row.name
                    && current.exerciseCount == row.exerciseCount
                    && current.payloadData == row.payloadData
                    && current.payloadVersion == row.payloadVersion
                    && current.updatedAt == row.updatedAt
                    && current.deletedAt == nil
                if same { continue }
                current.name = row.name
                current.exerciseCount = row.exerciseCount
                current.payloadData = row.payloadData
                current.payloadVersion = row.payloadVersion
                current.updatedAt = row.updatedAt
                current.deletedAt = nil
            } else {
                let routine = CustomRoutine(
                    id: row.id,
                    name: row.name,
                    exerciseCount: row.exerciseCount,
                    payloadData: row.payloadData,
                    payloadVersion: row.payloadVersion,
                    createdAt: row.updatedAt,
                    updatedAt: row.updatedAt,
                    originDevice: "phone-sync")
                context.insert(routine)
                byID[row.id] = routine
            }
            changed += 1
        }
        if changed > 0 { try context.save() }
        return changed
    }
}
#endif
