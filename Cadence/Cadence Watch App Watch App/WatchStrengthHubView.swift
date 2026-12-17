import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Strength chooser shown from Today's Strength card: Quick Lift, Suggested,
/// or a previous workout used as a template.
struct WatchStrengthHubView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                NavigationLink {
                    WatchStrengthView(title: "Strength", skipsWarmup: true)
                } label: {
                    WatchConceptRow(
                        title: "Quick Lift",
                        icon: "plus",
                        fill: WatchTone.accentSoft,
                        showsChevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.hub.quick")

                NavigationLink {
                    WatchHomeSuggestedStrengthView()
                } label: {
                    WatchConceptRow(
                        title: "Suggested",
                        icon: "sparkles",
                        iconColor: WatchTone.accent,
                        fill: WatchTone.surface,
                        showsChevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.hub.suggested")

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
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.hub.previous")
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("Strength")
        .accessibilityIdentifier("watchStrength.hub")
    }
}
