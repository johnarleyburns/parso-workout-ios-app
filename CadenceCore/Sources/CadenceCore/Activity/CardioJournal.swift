import Foundation

/// A copy of a phone-recorded workout in progress. If the app or the phone
/// stops, the next launch offers what was recorded so far.
public struct CardioJournalEntry: Codable, Equatable, Sendable {
    public var sessionID: UUID
    public var type: CardioType
    public var start: Date
    public var savedAt: Date
    public var track: RouteTrackBuilder?
    public var hrSamples: [HRSamplePoint]
    public var laps: [CardioLap]
    public var customTitle: String?
    public var goalMeters: Double?
    /// The race this workout is a leg of.
    public var multisport: MultisportLegReference?

    public init(sessionID: UUID, type: CardioType, start: Date, savedAt: Date, track: RouteTrackBuilder?,
                hrSamples: [HRSamplePoint], laps: [CardioLap], customTitle: String?, goalMeters: Double?) {
        self.sessionID = sessionID
        self.type = type
        self.start = start
        self.savedAt = savedAt
        self.track = track
        self.hrSamples = hrSamples
        self.laps = laps
        self.customTitle = customTitle
        self.goalMeters = goalMeters
    }

    /// Worth offering: a few seconds of a mistaken start is not.
    public var isWorthRecovering: Bool { savedAt.timeIntervalSince(start) >= 60 }

    public var summary: CardioWorkoutSummary {
        let elapsed = max(0, savedAt.timeIntervalSince(start))
        var detail = CardioActivityDetail()
        detail.pauses = CardioPauses.normalized(track?.finishedPauses(at: elapsed) ?? [], duration: elapsed)
        detail.laps = laps
        detail.multisport = multisport
        var summary = CardioWorkoutSummary(id: sessionID, type: type, start: start, end: savedAt,
                                           distanceMeters: track?.distanceMeters, hrSamples: hrSamples,
                                           route: track?.fixes ?? [], detail: detail)
        summary.customTitle = customTitle
        summary.targetDistanceMeters = goalMeters
        return summary
    }
}

/// One file, replaced as the workout goes on and removed when it is saved.
public struct CardioJournalStore: Sendable {
    /// Losing at most this much is acceptable; writing more often wears battery.
    public static let interval: TimeInterval = 20
    private let url: URL

    public init(url: URL) { self.url = url }

    public init(directory: URL) { self.init(url: directory.appendingPathComponent("cardio-in-progress.plist")) }

    public func save(_ entry: CardioJournalEntry) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try encoder.encode(entry).write(to: url, options: .atomic)
    }

    public func load() -> CardioJournalEntry? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? PropertyListDecoder().decode(CardioJournalEntry.self, from: data)
    }

    public func clear() { try? FileManager.default.removeItem(at: url) }
}
