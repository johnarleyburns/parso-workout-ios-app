import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Strength chooser shown from Today's Strength card: Routines (built-in and
/// custom), Coach's Pick (today's personalized suggestion), Previous
/// templates, or an Empty workout like the former Quick Lift.
struct WatchStrengthHubView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                NavigationLink {
                    WatchStrengthRoutinesView()
                } label: {
                    WatchConceptRow(
                        title: "Routines",
                        icon: "list.bullet",
                        fill: WatchTone.accentSoft,
                        showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchStrength.hub.routines")

                NavigationLink {
                    WatchHomeSuggestedStrengthView()
                } label: {
                    WatchConceptRow(
                        title: "Coach's Pick",
                        icon: "sparkles",
                        iconColor: WatchTone.accent,
                        fill: WatchTone.surface,
                        showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchStrength.hub.coachPick")

                NavigationLink {
                    WatchPreviousListView()
                } label: {
                    WatchConceptRow(
                        title: "Previous",
                        icon: "arrow.uturn.backward",
                        iconColor: WatchTone.secondary,
                        fill: WatchTone.surface,
                        showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchStrength.hub.previous")

                NavigationLink {
                    WatchStrengthView(title: String(localized: "Strength"), skipsWarmup: true)
                } label: {
                    WatchConceptRow(
                        title: "Empty",
                        icon: "square.dashed",
                        iconColor: WatchTone.accent,
                        fill: WatchTone.surface,
                        showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchStrength.hub.empty")
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchStrength.hub.dismiss")
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Strength")
        .accessibilityIdentifier("watchStrength.hub")
    }
}
