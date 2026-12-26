import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screens 047 / 049–053 — steady cardio live face. Turn the
/// Digital Crown through the enabled metric faces within one session; all
/// faces share the same timer and heart-rate/sensor owner. Lowering the wrist
/// goes back to the first face, so a sleeve on the Crown never hides it.
struct WatchCardioView: View {
    let metrics: CardioMetricsModel
    let kind: WorkoutConfigurationSpec.CardioKind
    let spec: WorkoutConfigurationSpec
    var initialFace: WatchCardioFace? = nil
    /// False while another page, such as Controls or the map, is in front.
    var isShowing = true

    @Environment(AppSettings.self) private var watchSettings
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(\.scenePhase) private var scenePhase
    @State private var face: WatchCardioFace = .overview
    @State private var faceSelection: Double = 0
    @State private var configured = false
    @FocusState private var crownFocused: Bool

    private var availableFaces: [WatchCardioFace] {
        var faces = WatchWorkoutViewPreferences.orderedFaces(
            for: kind, targetAvailable: spec.targetZone != nil)
        if let initialFace, !faces.contains(initialFace) {
            faces.append(initialFace)
        }
        return faces
    }

    var body: some View {
        let faces = availableFaces
        let presentation = WatchCardioLivePresenter.present(
            elapsed: metrics.elapsed, bpm: metrics.hrBPM, distanceMeters: metrics.distanceMeters,
            heartRateEnabled: metrics.heartRateEnabled, gpsEnabled: metrics.gpsEnabled,
            distanceUnit: metrics.distanceUnit,
            intensityProfile: watchSettings.resolvedCardioIntensityProfile)
        VStack(spacing: 3) {
            ScrollView {
                faceContent(presentation)
                    .frame(maxWidth: .infinity, alignment: .top)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(ticker: faceTitle, showsBack: false)
            // Behind the page, so taps on it are never spent on taking focus.
            .background {
                Color.clear
                    .focusable()
                    .focused($crownFocused)
                    .digitalCrownRotation(
                        $faceSelection,
                        from: 0,
                        through: Double(max(1, faces.count - 1)),
                        by: 1,
                        sensitivity: .low,
                        isContinuous: false,
                        isHapticFeedbackEnabled: true)
                    .accessibilityHidden(true)
            }
            .defaultFocus($crownFocused, true)
            .onChange(of: faceSelection) { _, value in
                guard isShowing, !isLuminanceReduced else { return showFirstFace() }
                selectFace(Int(value.rounded()))
            }
            .onChange(of: isLuminanceReduced) { _, _ in showFirstFace() }
            .onChange(of: scenePhase) { _, _ in showFirstFace() }
            .onAppear {
                crownFocused = true
                guard !configured else { return }
                configured = true
                let wanted = initialFace
                    ?? WatchWorkoutViewPreferences.firstFace(for: kind)
                let faces = availableFaces
                let resolved = faces.contains(wanted) ? wanted : .overview
                selectFace(faces.firstIndex(of: resolved) ?? 0)
            }
            .accessibilityIdentifier("watch.cardio.live")
    }

    @ViewBuilder
    private func faceContent(_ presentation: WatchCardioLivePresentation) -> some View {
        switch face {
        case .overview:
            WatchCardioOverviewFace(metrics: metrics, kind: kind, spec: spec, presentation: presentation)
        case .performance:
            WatchCardioPerformanceFace(metrics: metrics, spec: spec, presentation: presentation)
        case .heart:
            WatchCardioHeartFace()
        case .time:
            WatchCardioTimeFace(metrics: metrics, spec: spec)
        case .laps:
            WatchCardioLapsFace(metrics: metrics, kind: kind, spec: spec,
                                presentation: presentation, lapCount: activeLapCount)
        case .target:
            WatchCardioTargetFace(metrics: metrics, spec: spec, presentation: presentation)
        }
    }

    private var activeLapCount: Int {
        kind == .swim ? metrics.lapCount : metrics.manualLapCount
    }

    /// Quietly back to the face the workout opened with.
    private func showFirstFace() {
        guard initialFace == nil, let first = availableFaces.first else { return }
        if face != first { face = first }
        if faceSelection != 0 { faceSelection = 0 }
    }

    private func selectFace(_ index: Int) {
        let faces = availableFaces
        let clamped = max(0, min(faces.count - 1, index))
        let next = faces[clamped]
        if next != face {
            face = next
            WatchHaptics.tap()
        }
        if faceSelection != Double(clamped) {
            faceSelection = Double(clamped)
        }
    }

    private var faceTitle: String {
        switch face {
        case .overview, .performance:
            return sportTitle
        case .time:
            return String(localized: "Time")
        case .laps:
            return String(localized: "Laps")
        case .heart:
            return String(localized: "Heart rate")
        case .target:
            return String(localized: "Target")
        }
    }

    private var sportTitle: String {
        switch kind {
        case .run: return String(localized: "Run")
        case .walk: return String(localized: "Walk")
        case .cycle: return String(localized: "Cycle")
        case .swim: return String(localized: "Swim")
        case .rowing: return String(localized: "Row")
        case .boxing: return String(localized: "Boxing")
        case .hiit: return String(localized: "Intervals")
        case .elliptical: return String(localized: "Elliptical")
        case .stairClimber: return String(localized: "Stairs")
        case .dance: return String(localized: "Dance")
        case .other: return String(localized: "Custom Cardio")
        case .strength: return String(localized: "Strength")
        }
    }
}
