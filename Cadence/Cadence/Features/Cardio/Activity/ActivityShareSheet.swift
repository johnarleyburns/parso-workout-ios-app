import CoreTransferable
import MapKit
import SwiftUI
import UniformTypeIdentifiers
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Shares one activity as a picture or as a file another app can read. Nothing
/// is uploaded: the person picks where it goes in the system share sheet.
struct ActivityShareSheet: View {
    let activity: ExportCardio
    let route: [LocationFix]
    let metrics: [ActivityMetric]
    let title: String
    let type: CardioType

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var image: ActivityImage?
    @State private var files: [ActivityFileWriter.Format: URL] = [:]
    @State private var failed = false

    private var preferences: ActivityPreferences { .shared }
    private var hiddenMeters: Double { preferences.hiddenRouteMeters }
    private static let choices: [Double] = [0, 200, 400, 800]

    var body: some View {
        NavigationStack {
            List {
                if route.count > 1 {
                    Section {
                        Picker("Hide start and end", selection: Binding(
                            get: { hiddenMeters }, set: { preferences.hiddenRouteMeters = $0 })) {
                            ForEach(Self.choices, id: \.self) { meters in
                                if meters == 0 { Text("Off").tag(meters) } else { Text(verbatim: radius(meters)).tag(meters) }
                            }
                        }
                        .accessibilityIdentifier("activityShare.hide")
                    } footer: {
                        Text("Leaves out every part of the route this close to where it started or finished, so it does not show where you live.")
                    }
                }
                Section("Picture") {
                    if let image {
                        Image(uiImage: image.preview)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .accessibilityLabel(Text("Activity picture"))
                        ShareLink(item: image, preview: SharePreview(title, image: Image(uiImage: image.preview))) {
                            Label("Share picture", systemImage: "photo")
                        }
                        .accessibilityIdentifier("activityShare.picture")
                    } else {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 120)
                    }
                }
                Section {
                    ForEach(ActivityFileWriter.Format.allCases) { format in
                        if let url = files[format] {
                            ShareLink(item: url) {
                                Label(format == .fit ? "Share FIT file" : "Share GPX file", systemImage: "doc")
                            }
                            .accessibilityIdentifier("activityShare.\(format.rawValue)")
                        }
                    }
                    if failed { Text("The file could not be made. Try again.").foregroundStyle(CadenceTheme.destructive) }
                } header: {
                    Text("File")
                } footer: {
                    Text("FIT holds the most: route, heart rate, laps and sensors. Strava, Garmin Connect and other training sites can import both.")
                }
            }
            .navigationTitle("Share activity")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() } }
            }
        }
        .task(id: hiddenMeters) { await prepare() }
    }

    private func radius(_ meters: Double) -> String {
        settings.distanceUnit == .miles ? String(format: "%.0f yd", meters / DistanceFormat.metersPerYard)
                                        : String(format: "%.0f m", meters)
    }

    private func prepare() async {
        image = nil
        failed = false
        let shown = RouteAnalysis.trimmed(route, hiding: hiddenMeters)
        makeFiles()
        image = await ActivityImage.make(route: shown, metrics: metrics, title: title, type: type)
    }

    private func makeFiles() {
        files = [:]
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("activity-share", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for format in ActivityFileWriter.Format.allCases
        where ActivityFileWriter.supports(format, hasRoute: route.count > 1) {
            let url = folder.appendingPathComponent(
                ActivityFileWriter.filename(type: type, start: activity.start, format: format))
            do {
                try ActivityFileWriter.data(for: activity, format: format, hiding: hiddenMeters).write(to: url, options: .atomic)
                files[format] = url
            } catch {
                failed = true
            }
        }
    }
}

/// The shareable picture: the route on a map, or a plain card without one.
struct ActivityImage: Transferable {
    let png: Data
    let preview: UIImage

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.png }
    }

    @MainActor
    static func make(route: [LocationFix], metrics: [ActivityMetric], title: String, type: CardioType) async -> ActivityImage? {
        let map = route.count > 1 ? await snapshot(of: route) : nil
        let renderer = ImageRenderer(content: ActivityCard(map: map, title: title, symbol: type.symbol,
                                                           metrics: Array(metrics.prefix(4)), type: type))
        renderer.scale = 3
        guard let image = renderer.uiImage, let png = image.pngData() else { return nil }
        return ActivityImage(png: png, preview: image)
    }

    @MainActor
    private static func snapshot(of route: [LocationFix]) async -> UIImage? {
        let options = MKMapSnapshotter.Options()
        options.size = CGSize(width: 360, height: 300)
        options.scale = 3
        options.region = RouteRegion.region(for: route)
        options.preferredConfiguration = MKStandardMapConfiguration(emphasisStyle: .muted)
        guard let snapshot = try? await MKMapSnapshotter(options: options).start() else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        return UIGraphicsImageRenderer(size: options.size, format: format).image { context in
            snapshot.image.draw(at: .zero)
            let path = UIBezierPath()
            for (i, fix) in route.enumerated() {
                let point = snapshot.point(for: CLLocationCoordinate2D(latitude: fix.lat, longitude: fix.lon))
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.lineWidth = 4
            path.lineJoinStyle = .round
            path.lineCapStyle = .round
            UIColor(CadenceTheme.cardio).setStroke()
            path.stroke()
        }
    }
}

enum RouteRegion {
    static func region(for route: [LocationFix]) -> MKCoordinateRegion {
        let lats = route.map(\.lat), lons = route.map(\.lon)
        let minLat = lats.min() ?? 0, maxLat = lats.max() ?? 0, minLon = lons.min() ?? 0, maxLon = lons.max() ?? 0
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
            span: MKCoordinateSpan(latitudeDelta: max(0.004, (maxLat - minLat) * 1.35),
                                   longitudeDelta: max(0.004, (maxLon - minLon) * 1.35)))
    }
}

/// Fixed colors and size: a picture has no dark mode or text-size setting.
private struct ActivityCard: View {
    let map: UIImage?
    let title: String
    let symbol: String
    let metrics: [ActivityMetric]
    let type: CardioType

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let map { Image(uiImage: map).resizable().scaledToFit() }
            VStack(alignment: .leading, spacing: 12) {
                Label { Text(verbatim: title) } icon: { Image(systemName: symbol) }
                    .font(CadenceType.title)
                HStack(alignment: .top, spacing: 18) {
                    ForEach(metrics.filter { $0.kind != .elapsedTime }.prefix(3)) { metric in
                        VStack(alignment: .leading, spacing: 2) {
                            caption(metric.kind).font(CadenceType.caption).foregroundStyle(.white.opacity(0.7))
                            Text(verbatim: metric.value).font(CadenceType.bodySemibold)
                        }
                    }
                }
                Text(verbatim: "Cladiron").font(CadenceType.captionSemibold).foregroundStyle(.white.opacity(0.7))
            }
            .padding(.horizontal, 20)
            .padding(.top, map == nil ? 20 : 0)
            .padding(.bottom, 20)
        }
        .foregroundStyle(.white)
        .frame(width: 360, alignment: .leading)
        .background(Color(red: 0.08, green: 0.11, blue: 0.16))
    }

    private func caption(_ kind: ActivityMetric.Kind) -> Text {
        switch kind {
        case .distance: return Text("Distance")
        case .movingTime: return Text("Moving time")
        case .rate: return type == .cycle ? Text("Avg speed") : Text("Avg pace")
        case .climb: return Text("Elevation")
        case .averageHR: return Text("Avg HR")
        case .maximumHR: return Text("Max HR")
        case .laps: return Text(String(localized: "activity.laps", defaultValue: "Laps"))
        case .cadence: return Text("Avg cadence")
        case .power: return Text("Avg power")
        case .elapsedTime: return Text("Total time")
        }
    }
}
