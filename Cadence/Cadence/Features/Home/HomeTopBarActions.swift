import SwiftUI
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The two stable Home destinations, grouped into one glass capsule instead of
/// an overflow menu. Strength/Cardio week live behind the "More…" links in the
/// This Week panel, so the toolbar never hides routine navigation.
struct HomeTopBarActions: View {
    let onHistory: () -> Void
    let onSettings: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            action(systemImage: "clock.arrow.circlepath",
                   label: "History",
                   identifier: "home.history",
                   action: onHistory)
            Divider()
                .frame(height: 18)
                .padding(.horizontal, 2)
            action(systemImage: "gearshape",
                   label: "Settings",
                   identifier: "home.settings",
                   action: onSettings)
        }
        .padding(.horizontal, 4)
        .frame(minHeight: 44)
        // iOS 26's toolbar already draws one Liquid Glass capsule around the
        // item. A second glassEffect here produced the double circle.
        .cadenceToolbarGlassFallback(in: Capsule())
        .accessibilityElement(children: .contain)
    }

    private func action(systemImage: String, label: LocalizedStringKey,
                        identifier: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(CadenceType.bodySemibold)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}
