import Foundation

public enum MindfulnessPracticeKind: String, Codable, CaseIterable, Sendable {
    case yoga
    case meditation
}

public enum MindfulnessSource: String, Codable, Sendable {
    case iphone
    case watch
}

#if canImport(SwiftData)
import SwiftData

/// One completed yoga or meditation session. Additive model: existing stores
/// open with a lightweight migration, and no strength/cardio row is touched.
@Model
public final class MindfulnessSession {
    public var id: UUID = UUID()
    public var kindRaw: String = MindfulnessPracticeKind.yoga.rawValue
    public var start: Date = Date()
    public var endedAt: Date?
    public var plannedDurationSeconds: Int = 0
    public var practiceSeconds: Double = 0
    public var routineID: String?
    public var routineTitle: String?
    public var completedSteps: Int = 0
    public var totalSteps: Int = 0
    public var sourceRaw: String = MindfulnessSource.iphone.rawValue
    public var notes: String?
    public var isLogged: Bool = false
    public var updatedAt: Date = Date()

    public init(
        id: UUID = UUID(),
        kind: MindfulnessPracticeKind,
        start: Date = Date(),
        endedAt: Date? = nil,
        plannedDurationSeconds: Int = 0,
        practiceSeconds: Double = 0,
        routineID: String? = nil,
        routineTitle: String? = nil,
        completedSteps: Int = 0,
        totalSteps: Int = 0,
        source: MindfulnessSource = .iphone,
        notes: String? = nil,
        isLogged: Bool = false,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.kindRaw = kind.rawValue
        self.start = start
        self.endedAt = endedAt
        self.plannedDurationSeconds = plannedDurationSeconds
        self.practiceSeconds = practiceSeconds
        self.routineID = routineID
        self.routineTitle = routineTitle
        self.completedSteps = completedSteps
        self.totalSteps = totalSteps
        self.sourceRaw = source.rawValue
        self.notes = notes
        self.isLogged = isLogged
        self.updatedAt = updatedAt
    }

    public var kind: MindfulnessPracticeKind {
        MindfulnessPracticeKind(rawValue: kindRaw) ?? .yoga
    }

    public var source: MindfulnessSource {
        MindfulnessSource(rawValue: sourceRaw) ?? .iphone
    }
}
#endif
