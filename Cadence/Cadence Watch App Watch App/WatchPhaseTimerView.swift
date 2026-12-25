import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Shared warm-up / cool-down face. The phase name stays in the status row;
/// the face scrolls vertically and one floating green checkmark in the bottom
/// centre confirms the phase (skip warm-up / end cool-down) immediately.
struct WatchPhaseTimerView: View {
    let title: String
    let tint: Color
    let remaining: Int
    let bpm: Double?
    let centerAccessibilityLabel: Text
    let identifierPrefix: String
    let centerAccessibilityIdentifier: String
    let onCenter: () -> Void
    var progress: Double? = nil

    @Environment(AppSettings.self) private var settings

    var body: some View {
        ZStack {
            WatchTone.canvas.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 6) {
                    WatchMetricText(text: formatTime(remaining))
                        .foregroundStyle(WatchTone.primary)
                    WatchLiveHeartRateBadge(bpm: bpm, zoneCode: zoneCode)
                        .watchBodySemibold()
                    if let progress {
                        WatchLinearProgressBar(progress: min(1, max(0, progress)), tint: tint)
                            .padding(.horizontal, 8)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 8)
                .padding(.top, 4)
                .padding(.bottom, 64)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            floatingToolbar
        }
        .watchScreenTitle(verbatim: title, showsBack: false)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("\(identifierPrefix).phase")
    }

    /// Single floating confirmation action, styled like the set-entry log
    /// checkmark and centred at the bottom above the scrolling face.
    private var floatingToolbar: some View {
        HStack {
            Spacer(minLength: 0)
            Button(action: onCenter) {
                Image(systemName: WatchSetEntryPresentation.logButtonSystemImage)
            }
            .buttonStyle(WatchSetActionButtonStyle(fill: WatchTone.confirmation, foreground: .black))
            .frame(width: 72)
            .accessibilityLabel(centerAccessibilityLabel)
            .accessibilityIdentifier(centerAccessibilityIdentifier)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .accessibilityIdentifier("\(identifierPrefix).floatingToolbar")
    }

    private var maxHR: Double {
        settings.cardioMaximumHROverride ?? CardioMath.defaultMaxHR(age: settings.userAge)
    }

    private var zoneCode: String? {
        WatchHeartRateZoneText.code(bpm: bpm, maxHR: maxHR)
    }

    private func formatTime(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
