import Foundation

internal extension Dictionary where Key == String, Value == Any {
    func object(_ key: String) -> [String: Any] {
        self[key] as? [String: Any] ?? [:]
    }

    func array(_ key: String) -> [Any] {
        self[key] as? [Any] ?? []
    }

    func string(_ key: String) -> String {
        self[key] as? String ?? ""
    }

    func int(_ key: String, default fallback: Int = 0) -> Int {
        if let value = self[key] as? NSNumber { return value.intValue }
        if let value = self[key] as? Int { return value }
        return fallback
    }

    func strings(_ key: String) -> [String] {
        array(key).compactMap { $0 as? String }
    }

    func objects(_ key: String) -> [[String: Any]] {
        array(key).compactMap { $0 as? [String: Any] }
    }
}

internal func requiredString(_ record: [String: Any], _ key: String) -> Bool {
    !record.string(key).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
}

internal func isBlank(_ value: Any?) -> Bool {
    guard let value else { return true }
    if let string = value as? String { return string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    if let array = value as? [Any] { return array.isEmpty }
    return false
}
