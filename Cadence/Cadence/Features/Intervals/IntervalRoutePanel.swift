import SwiftUI
import MapKit
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// Compact live route panel for a GPS interval session. It shows the same
/// growing polyline as the steady cardio screen, plus distance to the interval
/// timer, without replacing the phase colour/countdown that drives the workout.
struct IntervalRoutePanel: View {
    let coordinates: [CLLocationCoordinate2D]
    let distanceMeters: Double
    let paceSecPerKm: Double?

    var body: some View {
        VStack(spacing: 6) {
            Map(position: .constant(.userLocation(fallback: .automatic))) {
                UserAnnotation()
                if coordinates.count > 1 {
                    MapPolyline(coordinates: coordinates).stroke(.blue, lineWidth: 5)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .accessibilityIdentifier("interval.map")
            .accessibilityLabel("Route map, \(Format.distance(distanceMeters))")

            HStack {
                Label(Format.distance(distanceMeters), systemImage: "location.fill")
                Spacer()
                Label(CardioMath.formatPace(secPerKm: paceSecPerKm), systemImage: "speedometer")
            }
            .font(CadenceType.captionSemibold)
            .accessibilityIdentifier("interval.gpsMetrics")
        }
        .padding(8)
        .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 14))
    }
}
