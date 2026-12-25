import Foundation

// A word of the core package in the person's language. Linux has no String Catalogs.
#if os(Linux)
func coreText(_ key: String) -> String { key }
#else
func coreText(_ key: String.LocalizationValue) -> String { String(localized: key, bundle: .module) }
#endif
