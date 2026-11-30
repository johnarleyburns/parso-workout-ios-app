import Foundation

/// One canonical DB++ setup item. IDs are stable; labels and aliases are
/// localized data from the bundled database.
public struct EquipmentCatalogItem: Sendable, Equatable, Identifiable {
    public let id: String
    public let labels: [String: String]
    public let aliases: [String]
    public let implies: [String]

    public init(id: String, labels: [String: String], aliases: [String] = [],
                implies: [String] = []) {
        self.id = id
        self.labels = labels
        self.aliases = aliases
        self.implies = implies
    }

    public func label(locale: Locale = .current) -> String {
        for key in EquipmentCatalog.lookupKeys(for: locale) {
            if let value = labels[key], !value.isEmpty { return value }
        }
        return labels["en"] ?? id.replacingOccurrences(of: "_", with: " ")
    }
}

/// The canonical equipment vocabulary and the pure matching rules behind the
/// global Restrict Equipment setting. A requirement is performable when every
/// canonical ID is present in the expanded allowed set.
public enum EquipmentCatalog {
    public static let items: [EquipmentCatalogItem] = TrainingEngineBridge.equipmentCatalog.map {
        EquipmentCatalogItem(id: $0.id, labels: $0.labels,
                             aliases: $0.aliases, implies: $0.implies)
    }.sorted {
        $0.label(locale: Locale(identifier: "en"))
            .localizedCaseInsensitiveCompare($1.label(locale: Locale(identifier: "en"))) == .orderedAscending
    }

    public static let itemsByID: [String: EquipmentCatalogItem] =
        Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    public static let allIDs: Set<String> = Set(itemsByID.keys)

    /// Number of exercises whose required setup includes each canonical ID.
    public static let exerciseCountByID: [String: Int] = {
        var counts: [String: Int] = [:]
        for record in TrainingEngineBridge.exerciseRecords {
            for id in Set(record.requiredSetup) where itemsByID[id] != nil {
                counts[id, default: 0] += 1
            }
        }
        return counts
    }()

    public static func exerciseCount(for id: String) -> Int {
        exerciseCountByID[id] ?? 0
    }

    public static func label(for id: String, locale: Locale = .current) -> String {
        itemsByID[id]?.label(locale: locale) ?? id.replacingOccurrences(of: "_", with: " ")
    }

    /// One-way capability expansion: a power rack satisfies a squat rack, an
    /// adjustable bench satisfies a flat bench, and a pull-up/dip station
    /// satisfies both of its components.
    public static func expanded(_ allowed: Set<String>) -> Set<String> {
        var result: Set<String> = []
        var pending = Array(allowed)
        while let id = pending.popLast() {
            guard result.insert(id).inserted else { continue }
            pending.append(contentsOf: itemsByID[id]?.implies ?? [])
        }
        return result
    }

    public static func allows(requiredSetup: [String], allowed: Set<String>) -> Bool {
        guard !requiredSetup.isEmpty else { return true }
        return Set(requiredSetup).isSubset(of: expanded(allowed))
    }

    /// Alias resolution is intentionally forgiving for the same forms the
    /// database catalog documents (`pullup bar`, `pull-up bar`, `pull up bar`).
    public static func canonical(_ value: String) -> String? {
        aliasIndex[normalized(value)]
    }

    public static func canonicalIDs(from values: [String]) -> Set<String> {
        Set(values.compactMap(canonical))
    }

    static func lookupKeys(for locale: Locale) -> [String] {
        ExerciseNameLocalizer.lookupKeys(for: locale)
    }

    private static let aliasIndex: [String: String] = {
        var exact: [String: String] = [:]
        var variantIndex: [String: Set<String>] = [:]
        func add(_ phrase: String, _ id: String) {
            let key = normalized(phrase)
            guard !key.isEmpty else { return }
            exact[key] = exact[key].map { $0 == id ? id : "" } ?? id
            for variant in variants(of: phrase) {
                if let existing = exact[variant], existing != id { continue }
                variantIndex[variant, default: []].insert(id)
            }
        }
        for item in items {
            add(item.id.replacingOccurrences(of: "_", with: " "), item.id)
            for label in item.labels.values { add(label, item.id) }
            for alias in item.aliases { add(alias, item.id) }
        }
        for (key, ids) in variantIndex where ids.count == 1 && exact[key] == nil {
            exact[key] = ids.first
        }
        return exact
    }()

    private static func normalized(_ value: String) -> String {
        let folded = value.folding(options: [.caseInsensitive, .diacriticInsensitive],
                                   locale: Locale(identifier: "en_US_POSIX"))
        let characters = folded.unicodeScalars.map { scalar -> Character in
            CharacterSet.alphanumerics.contains(scalar) ? Character(scalar) : " "
        }
        return String(characters)
            .split(whereSeparator: { $0 == " " })
            .joined(separator: " ")
            .lowercased()
    }

    private static func variants(of value: String) -> Set<String> {
        let key = normalized(value)
        guard !key.isEmpty else { return [] }
        var result: Set<String> = [key, key.replacingOccurrences(of: " ", with: ""),
                                   key.replacingOccurrences(of: " ", with: "-")]
        if key.hasSuffix("s") && key.count > 3 {
            result.insert(String(key.dropLast()))
        } else {
            result.insert(key + "s")
        }
        return result
    }
}

/// Persisted, user-facing restriction policy. The default is an empty
/// exclusion set, which means every catalog item is checked.
public struct EquipmentRestrictionPolicy: Equatable, Sendable {
    public var excludedIDs: Set<String>

    public init(excludedIDs: Set<String> = []) {
        self.excludedIDs = excludedIDs
    }

    public var allowedIDs: Set<String> {
        EquipmentCatalog.allIDs.subtracting(excludedIDs)
    }

    public func allows(_ requiredSetup: [String]) -> Bool {
        EquipmentCatalog.allows(requiredSetup: requiredSetup, allowed: allowedIDs)
    }

    public mutating func setAllowed(_ id: String, _ allowed: Bool) {
        if allowed { excludedIDs.remove(id) } else { excludedIDs.insert(id) }
    }

    public mutating func reset() {
        excludedIDs.removeAll()
    }
}
