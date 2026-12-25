import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 056 — timing details and start action for the
/// legacy interval setup path.
struct WatchIntervalSetupView: View {
    let kind: String
    @Bindable var model: IntervalSetupModel
    let onStart: (IntervalPlan) -> Void

    @Environment(\.dismiss) private var dismiss

    private var isHIIT: Bool { kind.lowercased() == "hiit" }
    private var isBoxing: Bool { kind.lowercased() == "boxing" }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                if isHIIT {
                    hiitSetup
                } else if isBoxing {
                    boxingSetup
                } else {
                    genericSetup
                }

                Button {
                    WatchHaptics.tap()
                    onStart(intervalPlan())
                    dismiss()
                } label: {
                    Text("Start")
                        .watchBodyBold()
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .accessibilityIdentifier("intervalSetup.start")
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("intervalSetup.dismiss")
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(verbatim: isHIIT ? model.hiitProtocol.displayName : kind)
    }

    private var hiitSetup: some View {
        VStack(spacing: 6) {
            WatchTitleSubtitleCard(
                title: String(localized: "\(model.rounds) rounds"),
                subtitle: model.hiitProtocol.subtitle,
                showsChevron: true)
                .accessibilityIdentifier("intervalSetup.hiitSubtitle")
            WatchTitleSubtitleCard(
                title: String(localized: "Work"),
                subtitle: String(localized: "\(model.workSeconds) seconds"))
            WatchTitleSubtitleCard(
                title: String(localized: "Rest"),
                subtitle: String(localized: "\(model.restSeconds) seconds"))
        }
    }

    private var boxingSetup: some View {
        VStack(spacing: 6) {
            WatchTitleSubtitleCard(
                title: String(localized: "Rounds"),
                subtitle: "\(max(1, min(20, model.rounds)))",
                showsChevron: true)
            boxingChoiceRow(title: "Work", options: [(2, "2m"), (3, "3m")],
                            selection: $model.boxingRoundMinutes)
            boxingChoiceRow(title: "Rest", options: [(30, "30s"), (60, "60s")],
                            selection: $model.boxingRestSeconds)
        }
    }

    private func boxingChoiceRow(title: LocalizedStringKey, options: [(Int, String)],
                                 selection: Binding<Int>) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .watchBodySemibold()
                .foregroundStyle(WatchTone.primary)
                .fixedSize(horizontal: true, vertical: false)
                .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(options, id: \.0) { option in
                let selected = selection.wrappedValue == option.0
                Button {
                    WatchHaptics.tap()
                    selection.wrappedValue = option.0
                } label: {
                    Text(verbatim: option.1)
                        .watchBodyBold()
                        .foregroundStyle(selected ? WatchTone.accent : WatchTone.primary)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(selected ? WatchTone.accentSoft : WatchTone.surface))
                }
                .buttonStyle(.watchTap)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity, minHeight: 48)
    }

    private var genericSetup: some View {
        VStack(spacing: 6) {
            setupRow(String(localized: "Warmup"), value: $model.warmupSeconds,
                     range: 0...600, step: 60, format: timeFormat)
            setupRow(String(localized: "Rounds"), value: $model.rounds,
                     range: 1...30, step: 1, format: { "\($0)" })
            setupRow(String(localized: "Round"), value: $model.workSeconds,
                     range: 5...600, step: 60, format: timeFormat)
            setupRow(String(localized: "Rest"), value: $model.restSeconds,
                     range: 5...600, step: 30, format: timeFormat)
            setupRow(String(localized: "Cooldown"), value: $model.cooldownSeconds,
                     range: 0...600, step: 60, format: timeFormat)
        }
    }

    private func setupRow(_ label: String, value: Binding<Int>,
                          range: ClosedRange<Int>, step: Int,
                          format: @escaping (Int) -> String) -> some View {
        HStack(spacing: 3) {
            Text(label)
                .watchCaptionSemibold()
                .foregroundStyle(WatchTone.secondary)
                .frame(width: 54, alignment: .leading)
            stepButton(systemName: "minus.circle.fill", disabled: value.wrappedValue <= range.lowerBound) {
                value.wrappedValue = clamped(value.wrappedValue - step, range: range)
            }
            Text(format(value.wrappedValue))
                .watchBodySemibold()
                .monospacedDigit()
                .frame(width: 48)
            stepButton(systemName: "plus.circle.fill", disabled: value.wrappedValue >= range.upperBound) {
                value.wrappedValue = clamped(value.wrappedValue + step, range: range)
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 5)
        .background(WatchTone.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func stepButton(systemName: String, disabled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .watchBodySemibold()
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.watchTap)
        .foregroundStyle(disabled ? WatchTone.secondary.opacity(0.45) : WatchTone.primary)
        .disabled(disabled)
    }

    private func clamped(_ value: Int, range: ClosedRange<Int>) -> Int {
        max(range.lowerBound, min(range.upperBound, value))
    }

    private func timeFormat(_ s: Int) -> String {
        String(format: "%d:%02d", s / 60, s % 60)
    }

    private func intervalPlan() -> IntervalPlan {
        if isHIIT {
            return model.hiitIntervalPlan()
        } else if isBoxing {
            return model.boxingIntervalPlan()
        } else {
            return model.intervalPlan()
        }
    }
}
