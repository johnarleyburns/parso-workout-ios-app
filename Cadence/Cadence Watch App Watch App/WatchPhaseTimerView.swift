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
            VStack(spacing: 8) {
                Text(LocalizedStringKey(title))
                    .font(WatchType.bodySemibold)
                    .foregroundStyle(tint)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                WatchMetricText(text: formatTime(remaining))
                    .foregroundStyle(WatchTone.primary)
                WatchLiveHeartRateBadge(bpm: bpm, zoneCode: zoneCode)
                if let progress {
                    ProgressView(value: min(1, max(0, progress)))
                        .tint(tint)
                        .padding(.horizontal, 12)
                }
                if isPaused {
                    Text("PAUSED")
                        .font(WatchType.title)
                        .foregroundStyle(.yellow)
                        .accessibilityIdentifier("\(identifierPrefix).paused")
                    Button(action: onPause) {
                        Image(systemName: "play.fill")
                            .foregroundStyle(.green)
                            .frame(minWidth: 48, minHeight: 48)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Resume"))
                    .accessibilityIdentifier("\(identifierPrefix).resume")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .padding(.horizontal, 8)
        }
        .navigationTitle(LocalizedStringKey(isPaused ? "" : title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !isPaused {
                ToolbarItem(placement: .bottomBar) {
                    HStack(spacing: 8) {
                        Button(action: onPause) {
                            Image(systemName: WatchWarmUpControlPresentation.pauseSystemImage(isPaused: isPaused))
                                .foregroundStyle(.yellow)
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityLabel(isPaused ? Text("Resume") : Text("Pause"))
                        .accessibilityIdentifier("\(identifierPrefix).pause")

                        Spacer(minLength: 0)

                        Button(action: onCenter) {
                            Image(systemName: centerSystemImage)
                                .foregroundStyle(centerTint)
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityLabel(centerAccessibilityLabel)
                        .accessibilityIdentifier(centerAccessibilityIdentifier)

                        Spacer(minLength: 0)

                        Button(action: onAddOneMinute) {
                            Text(verbatim: WatchWarmUpControlPresentation.addOneMinuteLabel)
                                .font(WatchType.bodyBold)
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityLabel(Text("Add one minute"))
                        .accessibilityIdentifier("\(identifierPrefix).add")
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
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
