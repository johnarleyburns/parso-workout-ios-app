#if DEBUG
import Foundation

/// Debug-only coordination for the full-interface phone screenshots. Release
/// builds never compile this file, and production launches ignore every hook.
enum PhoneScreenshotSupport {
    static var interfaceScreen: PhoneScreenshotScreen? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-CadenceScreenshotScreen"),
              arguments.indices.contains(index + 1) else { return nil }
        return PhoneScreenshotScreen(rawValue: arguments[index + 1])
    }

    static var isCatalogAutoLaunch: Bool {
        ProcessInfo.processInfo.arguments.contains("-CadenceScreenshotCatalog")
    }

    static var isCatalogLaunch: Bool {
        isCatalogAutoLaunch || interfaceScreen != nil || PhoneStorePicture.requested != nil
    }

    /// True for any seeded screenshot capture (marketing or full-interface) so
    /// system permission prompts never cover a deterministic simulator frame.
    static var isScreenshotCapture: Bool {
        isCatalogLaunch || ProcessInfo.processInfo.arguments.contains("-CadenceScreenshotSeed")
    }

    static let catalogScreenDefaultsKey = "phone.screenshot.currentScreen"
    static let catalogStateFileName = "phone-screenshot-catalog.txt"

    static var catalogStateURL: URL {
        let fileManager = FileManager.default
        let documents = (try? fileManager.url(for: .documentDirectory, in: .userDomainMask,
                                              appropriateFor: nil, create: true))
            ?? fileManager.temporaryDirectory
        return documents.appendingPathComponent(catalogStateFileName)
    }

    static func publishCatalogState(_ state: String) {
        UserDefaults.standard.set(state, forKey: catalogScreenDefaultsKey)
        try? state.write(to: catalogStateURL, atomically: true, encoding: .utf8)
    }

    static func readCatalogState() -> String? {
        try? String(contentsOf: catalogStateURL, encoding: .utf8)
    }
}
#endif
