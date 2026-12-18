import Foundation

/// Locale normalization and deterministic fallback helpers.
///
/// Fallback order is always `requested locale -> base language -> en`.
public enum LocaleSupport {
    public static func normalize(_ locale: String?) -> String {
        let raw = (locale ?? "en")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "_", with: "-")
        guard !raw.isEmpty else { return "en" }
        let parts = raw.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
        guard let first = parts.first else { return "en" }
        var normalized = [first.lowercased()]
        for part in parts.dropFirst() {
            if part.count == 2 {
                normalized.append(part.uppercased())
            } else if part.count == 4 {
                normalized.append(part.prefix(1).uppercased() + part.dropFirst().lowercased())
            } else {
                normalized.append(part)
            }
        }
        return normalized.joined(separator: "-")
    }

    public static func candidates(_ locale: String?) -> [String] {
        let requested = normalize(locale)
        let parts = requested.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
        let base = parts.first ?? "en"
        var result = [requested]

        if base == "zh" {
            let script = parts.dropFirst().first { $0 == "Hans" || $0 == "Hant" }
            let region = parts.dropFirst().first { $0.count == 2 }
            if let script {
                let tag = "zh-\(script)"
                if !result.contains(tag) { result.append(tag) }
            } else if let region, ["CN", "SG", "MY"].contains(region) {
                result.append("zh-Hans")
            } else if let region, ["TW", "HK", "MO"].contains(region) {
                result.append("zh-Hant")
            }
        }

        if !result.contains(base) { result.append(base) }
        if !result.contains("en") { result.append("en") }
        return result
    }

    public static func searchable(_ value: String) -> String {
        let folded = value.folding(
            options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
            locale: Locale(identifier: "en_US_POSIX")
        )
        let collapsed = folded.replacingOccurrences(
            of: "\\s+",
            with: " ",
            options: .regularExpression
        )
        return collapsed.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
