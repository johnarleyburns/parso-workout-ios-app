import SwiftUI
import MapKit
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Where the workout went, straight under its numbers. A tap opens it larger.
struct CardioSummaryRouteCard: View {
    let route: [(lat: Double, lon: Double)]
    let onOpen: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            onOpen()
        } label: {
            CardioSummaryRouteMap(route: route, isInteractive: false)
                .allowsHitTesting(false)
                .frame(height: 240)
                .clipShape(RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Route"))
        .accessibilityHint(Text("Opens the large map"))
        .accessibilityIdentifier("summary.route")
    }
}

struct CardioSummaryRouteMap: View {
    let route: [(lat: Double, lon: Double)]
    let isInteractive: Bool

    var body: some View {
        Map(initialPosition: .region(region), interactionModes: isInteractive ? .all : []) {
            MapPolyline(coordinates: LiveRoute.points(route).map {
                CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon)
            })
            .stroke(CadenceTheme.cardio, lineWidth: 4)
        }
    }

    private var region: MKCoordinateRegion {
        let lats = route.map(\.lat), lons = route.map(\.lon)
        let minLat = lats.min() ?? 0, maxLat = lats.max() ?? 0
        let minLon = lons.min() ?? 0, maxLon = lons.max() ?? 0
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
            span: MKCoordinateSpan(latitudeDelta: max(0.005, (maxLat - minLat) * 1.4),
                                   longitudeDelta: max(0.005, (maxLon - minLon) * 1.4)))
    }
}
