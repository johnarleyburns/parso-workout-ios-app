import Foundation

/// Active interval title shown in the Watch top row. Combines the selected
/// cardio type with the protocol/preset name (for example "Cycle: Tabata").
public enum WatchIntervalTitlePresentation {
    public static func title(cardioType: String, intervalName: String) -> String {
        let type = cardioType.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = intervalName.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { return type }
        if type.isEmpty { return name }
        if name.caseInsensitiveCompare(type) == .orderedSame { return type }
        let prefix = type + ":"
        if name.lowercased().hasPrefix(prefix.lowercased()) { return name }
        return "\(type): \(name)"
    }
}
