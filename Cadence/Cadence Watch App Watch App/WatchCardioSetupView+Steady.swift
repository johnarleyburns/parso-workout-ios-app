import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchCardioSetupView {
    /// Everything about a steady workout on one page: place, goal and zone, with
    /// Start always in reach at the bottom. There is no second options page.
    var steadySetupContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    WatchHaptics.tap()
                    stage = .chooser
                } label: {
                    WatchTitleSubtitleCard(title: modeTitle(mode), showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityLabel(Text("Training mode"))
                .accessibilityValue(Text(modeTitle(mode)))
                .accessibilityIdentifier("watch.cardio.mode")

                WatchCardioGoalOptions(
                    distances: distancePresets,
                    goalDurationSeconds: $goalDurationSeconds,
                    goalDistanceMeters: $goalDistanceMeters,
                    goalZone: $goalZone)

                if usesGPSOption {
                    Button {
                        WatchHaptics.tap()
                        setGpsOn(!gpsOn)
                    } label: {
                        WatchTitleSubtitleCard(title: "GPS", subtitle: gpsOn ? "On" : "Off")
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityLabel(Text("GPS"))
                    .accessibilityValue(Text(gpsOn ? "On" : "Off"))
                    .accessibilityIdentifier("watch.cardio.gps")
                }
                if kind == .swim { swimOptions }
                if kind == .cycle {
                    NavigationLink {
                        WatchCardioSuggestReviewView(onStart: { start(suggestion: $0) })
                    } label: {
                        WatchTitleSubtitleCard(title: "Personalized",
                                               subtitle: "Cardio plan",
                                               showsChevron: true)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watch.cardio.personalized")
                }
                NavigationLink {
                    WatchWorkoutViewsView(kind: kind)
                } label: {
                    WatchTitleSubtitleCard(title: "\(displayName) views", showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watch.cardio.workoutViews")

                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watch.cardio.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            startButton(title: buttonTitle) { start(mode: .steady) }
                .accessibilityIdentifier("watch.cardio.start")
                .padding(.horizontal, 6)
                .padding(.top, 4)
                .background(WatchTone.canvas)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// Distance needs something that measures it: GPS, or a treadmill walk or run
    /// the Watch counts itself.
    private var distancePresets: [CardioGoalPreset] {
        let type = kind.cardioType
        guard CardioGoalPreset.offersDistance(type), kind != .cycle || gpsOn else { return [] }
        return CardioGoalPreset.short(for: type, unit: watchSettings.distanceUnit)
    }
}
