import Foundation
#if canImport(SwiftData)
import SwiftData
#endif

/// An owner-authored asana that sits alongside the bundled fydb++ catalog.
/// Pose references inside saved routines stay stable ids, so deleting one is a
/// soft delete and existing routine payloads are never rewritten.
#if canImport(SwiftData)
@Model
#endif
public final class CustomYogaPose {
    public var id: UUID = UUID()
    public var name: String = ""
    public var sanskritName: String = ""
    public var details: String = ""
    public var imageData: Data?
    public var defaultHoldSeconds: Int = 30
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var originDevice: String = ""
    public var deletedAt: Date?

    public init(id: UUID = UUID(), name: String = "", sanskritName: String = "",
                details: String = "", imageData: Data? = nil,
                defaultHoldSeconds: Int = 30, createdAt: Date = Date(),
                updatedAt: Date = Date(), originDevice: String = "",
                deletedAt: Date? = nil) {
        self.id = id
        self.name = name
        self.sanskritName = sanskritName
        self.details = details
        self.imageData = imageData
        self.defaultHoldSeconds = max(1, defaultHoldSeconds)
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.originDevice = originDevice
        self.deletedAt = deletedAt
    }

    public var isVisible: Bool { deletedAt == nil }
}

extension CustomYogaPose {
    public static let idPrefix = "custom-pose-"

    /// The value the catalog, browser, builder, and player all consume.
    public var yogaPose: YogaPose {
        let text = YogaPoseText(
            name: name,
            aliases: [],
            instructions: details,
            cues: [],
            modifications: [],
            avoidIf: [],
            breathCue: "")
        let media = imageData.map {
            YogaMedia(mediaID: "custom-media-\(id.uuidString)",
                      file: "",
                      author: "",
                      license: "",
                      licenseURL: "",
                      filePageURL: "",
                      attribution: name,
                      data: $0)
        }
        return YogaPose(
            id: Self.idPrefix + id.uuidString.lowercased(),
            englishName: name,
            sanskritName: sanskritName,
            category: "custom",
            defaultHoldSeconds: max(1, defaultHoldSeconds),
            media: media,
            text: ["en": text],
            locales: ["en"])
    }
}

#if canImport(SwiftData)
@MainActor
public enum CustomYogaPoseStore {
    public static func all(in context: ModelContext) throws -> [CustomYogaPose] {
        try context.fetch(FetchDescriptor<CustomYogaPose>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\CustomYogaPose.name),
                     SortDescriptor(\CustomYogaPose.createdAt)]))
    }

    @discardableResult
    public static func create(name: String,
                              sanskritName: String = "",
                              details: String = "",
                              imageData: Data? = nil,
                              defaultHoldSeconds: Int = 30,
                              id: UUID = UUID(),
                              originDevice: String = "",
                              in context: ModelContext,
                              now: Date = Date()) throws -> CustomYogaPose {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw CustomYogaPoseError.emptyName }
        let row = CustomYogaPose(
            id: id,
            name: trimmed,
            sanskritName: sanskritName.trimmingCharacters(in: .whitespacesAndNewlines),
            details: details.trimmingCharacters(in: .whitespacesAndNewlines),
            imageData: imageData,
            defaultHoldSeconds: max(1, defaultHoldSeconds),
            createdAt: now,
            updatedAt: now,
            originDevice: originDevice)
        context.insert(row)
        try context.save()
        return row
    }

    public static func update(_ row: CustomYogaPose,
                              name: String,
                              sanskritName: String,
                              details: String,
                              imageData: Data?,
                              defaultHoldSeconds: Int,
                              in context: ModelContext,
                              now: Date = Date()) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw CustomYogaPoseError.emptyName }
        row.name = trimmed
        row.sanskritName = sanskritName.trimmingCharacters(in: .whitespacesAndNewlines)
        row.details = details.trimmingCharacters(in: .whitespacesAndNewlines)
        row.imageData = imageData
        row.defaultHoldSeconds = max(1, defaultHoldSeconds)
        row.updatedAt = now
        try context.save()
    }

    public static func softDelete(_ row: CustomYogaPose, in context: ModelContext,
                                  now: Date = Date()) throws {
        row.deletedAt = now
        row.updatedAt = now
        try context.save()
    }

    public static func restore(_ row: CustomYogaPose, in context: ModelContext,
                               now: Date = Date()) throws {
        row.deletedAt = nil
        row.updatedAt = now
        try context.save()
    }
}
#endif

public enum CustomYogaPoseError: LocalizedError, Equatable {
    case emptyName

    public var errorDescription: String? {
        switch self {
        case .emptyName:
            return String(localized: "Enter a pose name.", bundle: .module)
        }
    }
}
