import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import MapKit
import SwiftUI

/// The route so far, on the whole Watch face. Swipe right from the numbers of any
/// outdoor workout. It keeps the route in view by itself, so swiping always
/// changes the page and never drags the map.
struct WatchRoutePage: View {
    /// The map stays still while another page is showing.
    let isShowing: Bool
    @Environment(WatchWorkoutManager.self) private var manager

    @State private var fixes: [LocationFix] = []
    @State private var frame: LiveRoute.Frame?
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)

    var body: some View {
        Map(position: $position, interactionModes: []) {
            UserAnnotation()
            if fixes.count > 1 {
                MapPolyline(coordinates: fixes.map(Self.coordinate))
                    .stroke(WatchTone.accent, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            if let start = fixes.first {
                Annotation("Start", coordinate: Self.coordinate(start)) {
                    Circle().fill(WatchTone.primary).frame(width: 9, height: 9)
                        .overlay(Circle().stroke(WatchTone.canvas, lineWidth: 2))
                }
                .annotationTitles(.hidden)
            }
        }
        .mapControlVisibility(.hidden)
        .ignoresSafeArea()
        .overlay(alignment: .bottom) {
            if fixes.isEmpty {
                Text("Waiting for GPS")
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(WatchTone.canvas.opacity(0.75)))
                    .padding(.bottom, 8)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: isShowing) {
            while isShowing, !Task.isCancelled {
                refresh()
                try? await Task.sleep(for: .seconds(2))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Route map"))
        .accessibilityValue(Text(verbatim: DistanceFormat.distance(
            manager.route.distanceMeters, unit: DistanceFormat.storedUnit())))
        .accessibilityIdentifier("watch.cardio.map")
    }

    private func refresh() {
        let all = recorded
        guard all.last != fixes.last || fixes.isEmpty else { return }
        fixes = LiveRoute.points(all)
        guard let next = LiveRoute.frame(around: fixes, current: frame), next != frame else { return }
        frame = next
        withAnimation {
            position = .region(MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: next.latitude, longitude: next.longitude),
                span: MKCoordinateSpan(latitudeDelta: next.latitudeSpan, longitudeDelta: next.longitudeSpan)))
        }
    }

    private var recorded: [LocationFix] {
        #if DEBUG
        if WatchScreenshotSupport.isCatalogAutoLaunch || WatchScreenshotSupport.isScreenshotLaunch {
            return WatchScreenshotData.route
        }
        #endif
        return manager.route.track.fixes
    }

    private static func coordinate(_ fix: LocationFix) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: fix.lat, longitude: fix.lon)
    }
}
