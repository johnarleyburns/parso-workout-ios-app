import Foundation
import CadenceCore

/// The iPhone-only exercise photography catalog. It is deliberately a separate
/// target so the shared Core/Features targets can be linked by the Watch app
/// without embedding the full image catalog in its bundle.
public enum ExerciseImageCatalog {

    private static let positions = [0, 1]

    public static func imageURLs(forImageName name: String) -> [URL] {
        guard !name.isEmpty else { return [] }
        return positions.compactMap { position in
            Bundle.module.url(forResource: "\(position)",
                              withExtension: "heic",
                              subdirectory: "ExerciseImages/\(name)")
        }
    }

    /// Folder names that actually contain the first demonstration image.
    /// Built once so list rows can decide whether to offer a photo chevron
    /// without two bundle lookups per catalog entry on every redraw.
    private static let bundledImageNames: Set<String> = {
        guard let root = Bundle.module.resourceURL?
            .appendingPathComponent("ExerciseImages", isDirectory: true) else { return [] }
        let fileManager = FileManager.default
        guard let names = try? fileManager.contentsOfDirectory(atPath: root.path) else { return [] }
        return Set(names.filter { name in
            let folder = root.appendingPathComponent(name, isDirectory: true)
            return fileManager.fileExists(atPath: folder.appendingPathComponent("0.heic").path)
                || fileManager.fileExists(atPath: folder.appendingPathComponent("1.heic").path)
        })
    }()

    public static func hasImages(forImageName name: String) -> Bool {
        guard !name.isEmpty else { return false }
        return bundledImageNames.contains(name)
    }
}

public extension ExerciseLibrary {
    /// Local iPhone exercise-photo URLs. The Watch has its own smaller catalog.
    static func imageURLs(forImageName name: String?) -> [URL] {
        guard let name, !name.isEmpty else { return [] }
        return ExerciseImageCatalog.imageURLs(forImageName: name)
    }
}
