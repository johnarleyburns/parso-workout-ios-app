import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// One wrapping live status group: workout title, elapsed time, the Work/Rest
/// interval and the available heart rate. The first candidate keeps all four
/// on one line; the fallback stacks the title above the live values.
extension SessionView {
    var sessionStatusGroup: some View {
        SessionStatusGroup(
            title: session.title.isEmpty ? String(localized: "Workout") : session.title,
            clock: active.clock,
            isPaused: active.isPaused,
            timers: $timers)
    }
}

struct SessionStatusGroup: View {
    let title: String
    let clock: WorkoutClock
    let isPaused: Bool
    @Binding var timers: WorkoutTimersModel

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: CadenceTheme.rowGap) {
                    titleText
                    elapsedText(now: now)
                    intervalButton(now: now)
                    heartRate
                }
                VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                    titleText
                    HStack(alignment: .firstTextBaseline, spacing: CadenceTheme.rowGap) {
                        elapsedText(now: now)
                        intervalButton(now: now)
                        Spacer(minLength: 0)
                        heartRate
                    }
                }
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    titleText
                    elapsedText(now: now)
                    intervalButton(now: now)
                    heartRate
                }
            }
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .padding(.vertical, CadenceTheme.cardContentGap)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CadenceTheme.surface,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("session.header")
    }

    private var titleText: some View {
        Text(verbatim: title)
            .font(CadenceType.title)
            .foregroundStyle(CadenceTheme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func elapsedText(now: Date) -> some View {
        let time = Format.duration(clock.elapsed(now: now))
        return Text(verbatim: time)
            .font(CadenceType.bodySemibold.monospacedDigit())
            .foregroundStyle(isPaused ? CadenceTheme.textSecondary : CadenceTheme.textPrimary)
            .accessibilityIdentifier("session.elapsed")
            .accessibilityLabel(Text("Elapsed time \(time)\(isPaused ? String(localized: "Paused") : "")"))
    }

    private var heartRate: some View {
        SessionLiveHRInline()
            .accessibilityIdentifier("session.hr.center")
    }

    private func intervalButton(now: Date) -> some View {
        let value = Format.duration(timers.elapsed(now: now))
        let label = timers.mode == .work ? String(localized: "Work") : String(localized: "Rest")
        let nextLabel = timers.mode == .work ? String(localized: "Rest") : String(localized: "Work")
        let tint: Color = timers.mode == .work ? CadenceTheme.success : CadenceTheme.accentText
        return Button {
            let ref = Date()
            if timers.mode == .work {
                timers.beginRest(now: ref)
            } else {
                timers.beginWork(now: ref)
            }
            Haptics.selection()
        } label: {
            HStack(spacing: 5) {
                Text(label).font(CadenceType.bodySemibold)
                Text(verbatim: value).font(CadenceType.bodySemibold.monospacedDigit())
            }
            .foregroundStyle(timers.isRunning ? tint : CadenceTheme.textSecondary)
            .padding(.vertical, 4)
            .padding(.horizontal, 8)
            .background(tint.opacity(timers.isRunning ? 0.16 : 0.08),
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .frame(minHeight: CadenceTheme.hitTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("session.timer.interval")
        .accessibilityLabel(Text("\(label) interval \(value)\(timers.isRunning ? "" : String(localized: "Paused"))"))
        .accessibilityHint("Switches to the \(nextLabel) interval")
    }
}
