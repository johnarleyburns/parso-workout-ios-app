import SwiftUI
import MapKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Distance first and largest, then time, pace and heart rate in one row.
/// Runners read this mid-stride, so the numbers never shrink to fit a map.
struct OutdoorMetricBoard: View {
    let metrics: [RedesignCardioMetric]
    let idPrefix: String

    private var lead: RedesignCardioMetric? { metrics.first { $0.kind == .distance } ?? metrics.first }
    private var others: [RedesignCardioMetric] { metrics.filter { $0.kind != lead?.kind } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let lead {
                RedesignLiveMetric(title: LocalizedStringKey(lead.title), value: lead.value, unit: lead.unit,
                                   tint: CardioLiveMetricStack.tint(for: lead.kind),
                                   identifier: "\(idPrefix).\(lead.kind.rawValue)")
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 12) { row }
                VStack(alignment: .leading, spacing: 12) { row }
            }
        }
    }

    private var row: some View {
        ForEach(others) { metric in
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: metric.title)
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                HStack(alignment: .lastTextBaseline, spacing: 3) {
                    CadenceMetricText(text: metric.value, pointSize: 28)
                        .foregroundStyle(CardioLiveMetricStack.tint(for: metric.kind))
                        .accessibilityIdentifier("\(idPrefix).\(metric.kind.rawValue)")
                    if let unit = metric.unit, !unit.isEmpty {
                        Text(verbatim: unit)
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
            }
            .lineLimit(1)
            .fixedSize()
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}

/// How far along the goal is, how far is left and about how long that takes.
struct OutdoorGoalView: View {
    let recorder: CardioRecorder?
    let type: CardioType
    let goalMeters: Double

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            if let progress = LiveGoalProgress(goalMeters: goalMeters, coveredMeters: recorder?.distanceMeters ?? 0,
                                               movingSeconds: recorder?.movingSeconds(at: context.date) ?? 0) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: CardioGoalPreset.title(meters: goalMeters, type: type,
                                                              unit: DistanceFormat.storedUnit()))
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Spacer(minLength: 8)
                        if progress.isReached {
                            Text("Goal met ✓").cadenceFont(.bodySemibold).foregroundStyle(CadenceTheme.success)
                        } else {
                            Text("\(Format.distance(progress.remainingMeters)) to go")
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .monospacedDigit()
                        }
                    }
                    ProgressView(value: progress.fraction).tint(CadenceTheme.distance)
                    // Keeps its line before there is a pace, so nothing moves.
                    Group {
                        if let left = progress.secondsLeft {
                            Text("About \(Format.duration(left)) left at your average pace")
                        } else {
                            Text(verbatim: " ")
                        }
                    }
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("outdoor.goal")
            }
        }
    }
}

/// The route on a live workout screen: move and zoom it right there, or open it large.
struct OutdoorRouteCard: View {
    let location: LocationTracker
    let recorder: CardioRecorder?
    var height: CGFloat = 260
    let identifier: String
    @State private var showingLarge = false

    var body: some View {
        OutdoorRouteMapView(location: location, recorder: recorder)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
            .accessibilityIdentifier(identifier)
            .overlay(alignment: .bottomTrailing) {
                CadenceCircleButton(systemImage: "arrow.up.left.and.arrow.down.right", label: "Opens the large map",
                                    accessibilityIdentifier: "\(identifier).large") { showingLarge = true }
                    .padding(8)
            }
            .sheet(isPresented: $showingLarge) {
                OutdoorRouteSheet { OutdoorRouteMapView(location: location, recorder: recorder, isLarge: true) }
            }
    }
}

/// The route so far. It keeps the whole route in view by itself until someone
/// moves or zooms the map; from then on their view of it stays.
struct OutdoorRouteMapView: View {
    let location: LocationTracker
    let recorder: CardioRecorder?
    var isLarge = false

    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var frame: LiveRoute.Frame?

    var body: some View {
        let fixes = LiveRoute.points(location.fixes)
        Map(position: $position, interactionModes: isLarge ? .all : [.pan, .zoom]) {
            UserAnnotation()
            if fixes.count > 1 {
                MapPolyline(coordinates: fixes.map {
                    CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon)
                })
                .stroke(CadenceTheme.cardio, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            if let start = fixes.first {
                Annotation("Start", coordinate: CLLocationCoordinate2D(latitude: start.lat, longitude: start.lon)) {
                    Circle().fill(CadenceTheme.success).frame(width: 12, height: 12)
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                }
                .annotationTitles(.hidden)
            }
        }
        .mapControls {
            MapUserLocationButton()
            if isLarge {
                MapCompass()
                MapScaleView()
            }
        }
        .onAppear { follow(fixes) }
        .onChange(of: fixes.last) { _, _ in
            follow(LiveRoute.points(location.fixes))
        }
        .overlay(alignment: .top) { status(hasRoute: !fixes.isEmpty) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Route map, \(Format.distance(recorder?.distanceMeters ?? 0))")
    }

    @ViewBuilder
    private func status(hasRoute: Bool) -> some View {
        if location.denied || !hasRoute {
            Group {
                if location.denied {
                    Text("Location is off, so there is no route or distance. Turn it on in Settings.")
                } else {
                    Text("Finding GPS…")
                }
            }
            .cadenceFont(.captionSemibold)
            .foregroundStyle(CadenceTheme.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(CadenceTheme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(8)
            .accessibilityIdentifier("outdoor.gpsStatus")
        }
    }

    private func follow(_ fixes: [LocationFix]) {
        // Moved by hand, or sent back to where they are with the location button.
        if frame != nil, position.positionedByUser || position.followsUserLocation { return }
        guard let next = LiveRoute.frame(around: fixes, current: frame), next != frame else { return }
        frame = next
        position = .region(MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: next.latitude, longitude: next.longitude),
            span: MKCoordinateSpan(latitudeDelta: next.latitudeSpan, longitudeDelta: next.longitudeSpan)))
    }
}

/// The large map.
struct OutdoorRouteSheet<Content: View>: View {
    @ViewBuilder let map: () -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            map()
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("Route")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        CadenceToolbarIconButton(systemImage: "xmark", label: "Close") { dismiss() }
                    }
                }
        }
    }
}

/// Shown while the screen is locked against pockets, sleeves and rain. The
/// workout, the voice and the numbers carry on.
struct OutdoorUnlockBar: View {
    let onUnlock: () -> Void
    @State private var pressing = false

    var body: some View {
        Label("Hold to unlock", systemImage: pressing ? "lock.open.fill" : "lock.fill")
            .cadenceFont(.bodySemibold)
            .foregroundStyle(CadenceTheme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CGFloat(LayoutMetrics.actionButtonHeight))
            .background(CadenceTheme.card, in: Capsule())
            .contentShape(Capsule())
            .onLongPressGesture(minimumDuration: 0.8, perform: onUnlock, onPressingChanged: { pressing = $0 })
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onUnlock() }
            .accessibilityIdentifier("outdoor.unlock")
    }
}
