import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Two half-width effort buttons directly below the weight/reps fields:
/// RPE on the left, RIR on the right. Tapping either opens the effort picker
/// already switched to that scale.
struct WatchSetEffortModeRow: View {
    let selectedMode: WatchEffortMode
    let effortText: String?
    let onSelect: (WatchEffortMode) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(WatchEffortMode.allCases) { mode in
                let isSelected = selectedMode == mode
                Button {
                    WatchHaptics.tap()
                    onSelect(mode)
                } label: {
                    Text(verbatim: mode.displayName)
                        .watchBodyBold()
                        .foregroundStyle(isSelected ? WatchTone.accent : WatchTone.primary)
                        .frame(maxWidth: .infinity, minHeight: CGFloat(WatchSetEntryPresentation.metricFieldMinHeight))
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(isSelected ? WatchTone.accentSoft : WatchTone.buttonBackground))
                        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.watchTap)
                .accessibilityLabel(Text(verbatim: mode.displayName))
                .accessibilityValue(Text(verbatim: isSelected ? (effortText ?? "") : ""))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier(mode == .rpe ? "watchSet.rpe" : "watchSet.rir")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("watchSet.effortRow")
    }
}

/// Full-width secondary row used for Details and More below the effort row.
struct WatchSetFullWidthRowButton: View {
    let title: LocalizedStringKey
    let systemImage: String?
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .watchCaptionSemibold()
                }
                Text(title)
                    .watchBodySemibold()
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.secondary)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(WatchMenuCardButtonStyle())
        .accessibilityIdentifier(identifier)
    }
}
