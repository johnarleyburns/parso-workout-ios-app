import Foundation
import CadenceYogaMedia

/// Phone-side access to the bundled fydb++ thumbnails. The media target is
/// linked only into the phone app; the Watch shows text-only poses.
public enum YogaMediaAccess {
    public static func url(forMediaFile file: String) -> URL? {
        YogaMediaStore.url(forMediaFile: file)
    }
}
