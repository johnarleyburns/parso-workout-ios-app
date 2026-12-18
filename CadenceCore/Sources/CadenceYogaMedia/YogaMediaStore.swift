import Foundation

/// Resolves a fydb++ media record's `thumbs/...` path to the bundled 800 px
/// photo. The media target is linked only into the phone app.
public enum YogaMediaStore {
    public static func url(forMediaFile file: String) -> URL? {
        guard !file.isEmpty else { return nil }
        var name = file
        if name.hasPrefix("thumbs/") {
            name.removeFirst("thumbs/".count)
        }
        if name.hasSuffix(".jpg") {
            name.removeLast(".jpg".count)
        }
        return Bundle.module.url(
            forResource: name,
            withExtension: "jpg",
            subdirectory: "YogaMedia/thumbs"
        )
    }
}
