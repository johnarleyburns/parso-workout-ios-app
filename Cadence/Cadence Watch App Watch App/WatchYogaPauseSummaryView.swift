import SwiftUI
import CadenceCore

/// Left pager face for active Yoga: pause/resume, extra time, back, and end.
struct WatchYogaPauseSummaryView: View {
    let runner: YogaRoutineRunner
    let remainingText: String
    let locale: Locale
    let onPause: () -> Void
    let onResume: () -> Void
    let onAddThirty: () -> Void
    let onBack: () -> Void
    let onEnd: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                if let step = runner.currentStep {
                    WatchTitleSubtitleCard(
                        title: step.pose.text(for: locale.identifier).name,
                        subtitle: "\(remainingText) \(String(localized: "left"))")
                        .accessibilityIdentifier("watchYoga.paused.pose")
                }
                if runner.isPaused {
                    Button {
                        WatchHaptics.tap()
                        onResume()
                    } label: {
                        Text("Resume")
                            .watchBodyBold()
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .handGestureShortcut(.primaryAction)
                    .accessibilityIdentifier("watchYoga.resume")
                } else {
                    Button {
                        WatchHaptics.tap()
                        onPause()
                    } label: {
                        Text("Pause")
                            .watchBodyBold()
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(WatchPillStyle(kind: .secondary))
                    .accessibilityIdentifier("watchYoga.pause")
                }
                HStack(spacing: 6) {
                    Button("+30s") {
                        WatchHaptics.tap()
                        onAddThirty()
                    }
                    .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                    Button("Back") {
                        WatchHaptics.tap()
                        onBack()
                    }
                    .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                    .disabled(runner.stepIndex == 0)
                }
                Button {
                    WatchHaptics.tap()
                    onEnd()
                } label: {
                    Text("End practice")
                        .watchBodyBold()
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(WatchTone.surface))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchYoga.paused.end")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .accessibilityIdentifier("watchYoga.summaryFace")
    }
}

/// Floating circular control used at the bottom corners of the active Yoga face.
struct WatchYogaFloatingButton: View {
    let systemImage: String
    let accessibilityLabel: Text
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button {
            WatchHaptics.tap()
            action()
        } label: {
            Image(systemName: systemImage)
                .watchBodyBold()
                .frame(width: 38, height: 38)
                .background(Circle().fill(WatchTone.surface))
                .overlay(Circle().stroke(WatchTone.yoga.opacity(0.65), lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(identifier)
    }
}
