import Foundation

// Text the feature packages show, in the person's language. Linux has no String Catalogs.
#if os(Linux)
public func featureText(_ key: String) -> String { key }
#else
public func featureText(_ key: String.LocalizationValue) -> String {
    String(localized: key, bundle: FeatureLocalization.bundle)
}
#endif
