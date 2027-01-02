import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import MapKit
import SwiftUI

/// The route so far, on the whole Watch face. Swipe right from the numbers of any
/// outdoor workout. A swipe here changes the page; a tap opens the same map to
/// move with a finger and zoom, for finding the way.
struct WatchRoutePage: View {
    /// The map stays still while another page is showing.
    let isShowing: Bool
    @Environment(WatchWorkoutManager.self) private var manager
    @State private var isExploring = false

    var body: some View {
        WatchRouteMap(isActive: isShowing && !isExploring, isInteractive: false)
            .allowsHitTesting(false)
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.primary)
                    .padding(8)
                    .background(Circle().fill(WatchTone.canvas.opacity(0.75)))
                    .padding(8)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                WatchHaptics.tap()
                isExploring = true
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $isExploring) {
                WatchRouteMap(isActive: isExploring, isInteractive: true)
                    .accessibilityIdentifier("watch.cardio.map.explore")
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Route map"))
            .accessibilityValue(Text(verbatim: DistanceFormat.distance(
                manager.route.distanceMeters, unit: DistanceFormat.storedUnit())))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { isExploring = true }
            .accessibilityIdentifier("watch.cardio.map")
    }
}

/// One Apple map for both: following the route by itself, or explored by hand.
private struct WatchRouteMap: View {
    let isActive: Bool
    let isInteractive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(WatchWorkoutManager.self) private var manager

    @State private var fixes: [LocationFix] = []
    @State private var frame: LiveRoute.Frame?
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)

    var body: some View {
        Map(position: $position, interactionModes: isInteractive ? [.pan, .zoom] : []) {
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
        .mapControls {
            if isInteractive { MapUserLocationButton() }
        }
        .mapControlVisibility(isInteractive ? .automatic : .hidden)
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
        .task(id: isActive) {
            while isActive, !Task.isCancelled {
                refresh()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private func refresh() {
        let all = recorded
        guard all.last != fixes.last || fixes.isEmpty else { return }
        fixes = LiveRoute.points(all)
        // Moved by hand, or sent back to where they are with the location button.
        if frame != nil, position.positionedByUser || position.followsUserLocation { return }
        guard let next = LiveRoute.frame(around: fixes, current: frame), next != frame else { return }
        frame = next
        withAnimation(reduceMotion ? nil : .default) {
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
