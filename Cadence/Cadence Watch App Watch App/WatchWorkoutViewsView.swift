import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 064 — enable metrics and choose the first live
/// view per activity. Stored preferences are additive and default safely.
enum WatchWorkoutViewPreferences {
    private static let defaultEnabled: [WatchCardioFace] = [
        .overview, .performance, .time, .laps, .heart
    ]

    private static func firstFaceKey(for kind: WorkoutConfigurationSpec.CardioKind) -> String {
        "watch.cardio.firstFace.\(String(describing: kind))"
    }

    private static func enabledKey(for kind: WorkoutConfigurationSpec.CardioKind) -> String {
        "watch.cardio.enabledFaces.\(String(describing: kind))"
    }

    static func defaultFirstFace(for kind: WorkoutConfigurationSpec.CardioKind) -> WatchCardioFace {
        kind == .swim ? .overview : .performance
    }

    static func enabledFaces(for kind: WorkoutConfigurationSpec.CardioKind) -> Set<WatchCardioFace> {
        guard let raw = UserDefaults.standard.array(forKey: enabledKey(for: kind)) as? [String] else {
            return Set(defaultEnabled)
        }
        let faces = Set(raw.compactMap(WatchCardioFace.init(rawValue:)))
        return faces.isEmpty ? Set(defaultEnabled) : faces
    }

    static func setEnabled(_ enabled: Bool, face: WatchCardioFace,
                           for kind: WorkoutConfigurationSpec.CardioKind) {
        var faces = enabledFaces(for: kind)
        if enabled { faces.insert(face) } else { faces.remove(face) }
        if faces.isEmpty { faces.insert(face) }
        UserDefaults.standard.set(faces.map(\.rawValue).sorted(), forKey: enabledKey(for: kind))
        if !faces.contains(firstFace(for: kind)), let replacement = faces.first {
            setFirstFace(replacement, for: kind)
        }
    }

    static func firstFace(for kind: WorkoutConfigurationSpec.CardioKind) -> WatchCardioFace {
        guard let raw = UserDefaults.standard.string(forKey: firstFaceKey(for: kind)),
              let face = WatchCardioFace(rawValue: raw) else {
            return defaultFirstFace(for: kind)
        }
        return face
    }

    static func setFirstFace(_ face: WatchCardioFace,
                             for kind: WorkoutConfigurationSpec.CardioKind) {
        UserDefaults.standard.set(face.rawValue, forKey: firstFaceKey(for: kind))
        setEnabled(true, face: face, for: kind)
    }

    /// First view followed by the remaining enabled views in a stable order,
    /// with Target included only when the session actually has a target.
    static func orderedFaces(for kind: WorkoutConfigurationSpec.CardioKind,
                             targetAvailable: Bool) -> [WatchCardioFace] {
        var enabled = enabledFaces(for: kind)
        if targetAvailable { enabled.insert(.target) }
        let first = firstFace(for: kind)
        if enabled.contains(first) == false { enabled.insert(first) }
        let canonical: [WatchCardioFace] = [.overview, .performance, .time, .laps, .heart, .target]
        var ordered: [WatchCardioFace] = [first]
        ordered.append(contentsOf: canonical.filter { $0 != first && enabled.contains($0) })
        return ordered
    }
}

struct WatchWorkoutViewsView: View {
    let kind: WorkoutConfigurationSpec.CardioKind
    @State private var revision = 0

    private let editableFaces: [WatchCardioFace] = [.performance, .overview, .time, .laps, .heart]

    var body: some View {
        List {
            ForEach(editableFaces, id: \.self) { face in
                row(face)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                    .accessibilityIdentifier("watchWorkoutViews.\(face.rawValue)")
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        if enabled(face) && face != firstFace && editableFaces.filter(enabled).count > 1 {
                            Button(role: .destructive) {
                                WatchHaptics.tap()
                                WatchWorkoutViewPreferences.setEnabled(false, face: face, for: kind)
                                revision += 1
                            } label: {
                                Label("Turn off", systemImage: "eye.slash")
                            }
                        } else if !enabled(face) {
                            Button {
                                WatchHaptics.tap()
                                WatchWorkoutViewPreferences.setEnabled(true, face: face, for: kind)
                                revision += 1
                            } label: {
                                Label("Turn on", systemImage: "eye")
                            }
                        }
                    }
                    .contextMenu {
                        if enabled(face) && face != firstFace && editableFaces.filter(enabled).count > 1 {
                            Button("Turn off") {
                                WatchWorkoutViewPreferences.setEnabled(false, face: face, for: kind)
                                revision += 1
                            }
                        } else if !enabled(face) {
                            Button("Turn on") {
                                WatchWorkoutViewPreferences.setEnabled(true, face: face, for: kind)
                                revision += 1
                            }
                        }
                    }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle(Text("\(sportTitle) views"))
        .id(revision)
    }

    private func row(_ face: WatchCardioFace) -> some View {
        let isFirst = face == firstFace
        let isOn = enabled(face)
        return Button {
            WatchHaptics.tap()
            if !isOn {
                WatchWorkoutViewPreferences.setEnabled(true, face: face, for: kind)
            } else {
                WatchWorkoutViewPreferences.setFirstFace(face, for: kind)
            }
            revision += 1
        } label: {
            WatchTitleSubtitleCard(
                title: displayTitle(face),
                subtitle: isFirst ? String(localized: "First view")
                    : (isOn ? String(localized: "On") : String(localized: "Off")),
                fill: isFirst ? WatchTone.accentSoft : WatchTone.surface,
                showsCheck: isFirst,
                titleColor: isFirst ? WatchTone.accent : WatchTone.primary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(displayTitle(face)))
        .accessibilityValue(Text(isFirst ? String(localized: "First view")
            : (isOn ? String(localized: "On") : String(localized: "Off"))))
    }

    private var firstFace: WatchCardioFace {
        _ = revision
        return WatchWorkoutViewPreferences.firstFace(for: kind)
    }

    private func enabled(_ face: WatchCardioFace) -> Bool {
        _ = revision
        return WatchWorkoutViewPreferences.enabledFaces(for: kind).contains(face)
    }

    private func displayTitle(_ face: WatchCardioFace) -> String {
        switch face {
        case .performance:
            switch kind {
            case .cycle: return String(localized: "Speed")
            case .rowing: return String(localized: "Split")
            default: return String(localized: "Pace")
            }
        case .overview:
            return kind == .swim ? String(localized: "Distance") : String(localized: "Distance & goal")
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
        case .other: return String(localized: "Cardio")
        case .strength: return String(localized: "Strength")
        }
    }
}
