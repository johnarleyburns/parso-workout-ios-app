import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchCardioSetupView {
    /// The one page before a cardio workout: Steady state or Intervals, then what
    /// belongs to that choice, with Start always in reach at the bottom.
    var setupContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                WatchCardioModePicker(mode: mode) { picked in
                    mode = picked
                    watchSettings.lastCardioMode = picked
                }

                if mode == .intervals {
                    Button {
                        WatchHaptics.tap()
                        stage = .protocols
                    } label: {
                        WatchTitleSubtitleCard(
                            title: selectedOption.title,
                            subtitle: String(localized: "\(selectedOption.plan.workRounds) rounds"),
                            showsChevron: true)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watch.cardio.interval.change")
                } else {
                    WatchCardioGoalOptions(
                        distances: distancePresets,
                        goalDurationSeconds: $goalDurationSeconds,
                        goalDistanceMeters: $goalDistanceMeters,
                        goalZone: $goalZone)
                }

                if usesGPSOption {
                    Button {
                        WatchHaptics.tap()
                        setGpsOn(!gpsOn)
                    } label: {
                        WatchTitleSubtitleCard(title: "GPS", subtitle: gpsOn ? String(localized: "On") : String(localized: "Off"))
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityLabel(Text("GPS"))
                    .accessibilityValue(Text(gpsOn ? "On" : "Off"))
                    .accessibilityIdentifier("watch.cardio.gps")
                }
                if kind == .swim { swimOptions }
                if kind == .cycle, mode == .steady {
                    NavigationLink {
                        WatchCardioSuggestReviewView(onStart: { start(suggestion: $0) })
                    } label: {
                        WatchTitleSubtitleCard(title: String(localized: "Personalized"),
                                               subtitle: String(localized: "Cardio plan"),
                                               showsChevron: true)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watch.cardio.personalized")
                }
                NavigationLink {
                    WatchWorkoutViewsView(kind: kind)
                } label: {
                    WatchTitleSubtitleCard(title: String(localized: "\(displayName) views"), showsChevron: true)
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
            startButton(title: buttonTitle) { start(mode: mode) }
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
