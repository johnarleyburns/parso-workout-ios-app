import Foundation

extension HomeView {
    static let weatherDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEEMMMd")
        return f
    }()

    /// Abbreviated date shown beside the weather on Today (never the old
    /// upper-left header date).
    var weatherDateText: String { Self.weatherDateFormatter.string(from: .now) }
}
