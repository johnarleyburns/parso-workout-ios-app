import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Shared warm-up / cool-down face. The phase name lives in the navigation title
/// so the time and heart rate start higher; one bottom toolbar owns pause, the
/// center phase action, and +1.
struct WatchPhaseTimerView: View {
    let title: String
    let tint: Color
    var centerTint: Color = .white
    let remaining: Int
    let isPaused: Bool
    let bpm: Double?
    let centerSystemImage: String
    let centerAccessibilityLabel: Text
    let identifierPrefix: String
    let centerAccessibilityIdentifier: String
    let onPause: () -> Void
    let onCenter: () -> Void
    let onAddOneMinute: () -> Void
    var progress: Double? = nil

    @Environment(AppSettings.self) private var settings

    var body: some View {
        ZStack {
            WatchTone.canvas.ignoresSafeArea()
            VStack(spacing: 6) {
                Spacer(minLength: 0)
                WatchMetricText(text: formatTime(remaining))
                    .foregroundStyle(WatchTone.primary)
                WatchLiveHeartRateBadge(bpm: bpm, zoneCode: zoneCode)
                    .watchBodySemibold()
                if let progress {
                    WatchLinearProgressBar(progress: min(1, max(0, progress)), tint: progressTint)
                        .padding(.horizontal, 8)
                }
                if isPaused {
                    Text("PAUSED")
                        .watchBodyBold()
                        .foregroundStyle(WatchTone.intervals)
                        .accessibilityIdentifier("\(identifierPrefix).paused")
                }
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    circleButton(systemImage: WatchWarmUpControlPresentation.pauseSystemImage(isPaused: isPaused),
                                 tint: progressTint,
                                 accessibilityLabel: isPaused ? Text("Resume") : Text("Pause"),
                                 identifier: "\(identifierPrefix).pause",
                                 action: onPause)
                    circleButton(systemImage: centerSystemImage,
                                 tint: centerTint,
                                 accessibilityLabel: centerAccessibilityLabel,
                                 identifier: centerAccessibilityIdentifier,
                                 action: onCenter)
                    circleButton(text: WatchWarmUpControlPresentation.addOneMinuteLabel,
                                 tint: progressTint,
                                 accessibilityLabel: Text("Add one minute"),
                                 identifier: "\(identifierPrefix).add",
                                 action: onAddOneMinute)
                }
                .padding(.bottom, 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .padding(.horizontal, 8)
        }
        .navigationTitle(LocalizedStringKey(title))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var progressTint: Color {
        tint
    }

    private func circleButton(systemImage: String? = nil, text: String? = nil,
                              tint: Color, accessibilityLabel: Text,
                              identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if let systemImage {
                    Image(systemName: systemImage).watchTitle()
                } else if let text {
                    Text(verbatim: text).watchBodyBold()
                }
            }
            .foregroundStyle(tint)
            .frame(width: 48, height: 48)
            .background(Circle().fill(WatchTone.surface))
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(identifier)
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
