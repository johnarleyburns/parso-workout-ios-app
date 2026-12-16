import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct WatchIntervalSetupView: View {
    let kind: String
    @Bindable var model: IntervalSetupModel
    let onStart: (IntervalPlan) -> Void

    @Environment(\.dismiss) private var dismiss

    private var isHIIT: Bool { kind.lowercased() == "hiit" }
    private var isBoxing: Bool { kind.lowercased() == "boxing" }

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 185
            ScrollView {
                VStack(spacing: 6) {
                    if isHIIT {
                        hiitSetup(compact: compact)
                    } else if isBoxing {
                        boxingSetup(compact: compact)
                    } else {
                        genericSetup()
                    }

                    Button {
                        onStart(intervalPlan())
                        dismiss()
                    } label: {
                        Label("Start", systemImage: "play.fill")
                            .font(WatchType.bodySemibold)
                    }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .accessibilityIdentifier("intervalSetup.start")
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.horizontal, 8)
                .padding(.vertical, compact ? 3 : 6)
            }
        }
        .background(WatchTone.canvas.ignoresSafeArea())
    }

    // MARK: - HIIT protocol picker

    private func hiitSetup(compact: Bool) -> some View {
        VStack(spacing: 4) {
            Text(model.hiitProtocol.subtitle)
                .font(WatchType.bodySemibold)
                .foregroundStyle(WatchTone.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("intervalSetup.hiitSubtitle")
            Picker("", selection: $model.hiitProtocol) {
                ForEach(CadenceWorkoutFeatures.HIITProtocol.allCases, id: \.self) { proto in
                    Text(proto.displayName).tag(proto)
                }
            }
            .pickerStyle(.wheel)
            .frame(height: compact ? 60 : 80)
        }
    }

    // MARK: - Boxing setup (rounds, round, rest)

    private func boxingSetup(compact: Bool) -> some View {
        VStack(spacing: compact ? 2 : 4) {
            HStack {
                Spacer()
                Text("Boxing")
                    .font(WatchType.captionBold)
                    .foregroundStyle(.secondary)
            }
            boxingPickerRow("#Rnds", value: $model.rounds, range: 1...20, step: 1, format: { "\($0)" })
            boxingRadioRow(String(localized: "Work"), selection: $model.boxingRoundMinutes, options: [(2, "2 min"), (3, "3 min")])
            boxingRadioRow(String(localized: "Rest"), selection: $model.boxingRestSeconds, options: [(30, "30 sec"), (60, "60 sec")])
        }
    }

    private func boxingRadioRow(_ label: String, selection: Binding<Int>, options: [(value: Int, label: String)]) -> some View {
        let rowHeight: CGFloat = 44
        return HStack(spacing: 3) {
            Text(label)
                .font(WatchType.captionSemibold)
                .foregroundStyle(WatchTone.secondary)
                .frame(width: 40, alignment: .leading)

            ForEach(options, id: \.value) { option in
                Button {
                    selection.wrappedValue = option.value
                } label: {
                    Text(option.label)
                        .font(WatchType.bodySemibold)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(selection.wrappedValue == option.value ? WatchTone.accentSoft : WatchTone.surface)
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(selection.wrappedValue == option.value ? WatchTone.accent : Color.clear, lineWidth: 2))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection.wrappedValue == option.value ? .isSelected : [])
            }
        }
        .frame(minHeight: rowHeight)
        .padding(.horizontal, 5)
        .background(WatchTone.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func boxingPickerRow(_ label: String, value: Binding<Int>, range: ClosedRange<Int>, step: Int, format: @escaping (Int) -> String) -> some View {
        let rowHeight: CGFloat = 44
        return HStack(spacing: 3) {
            Text(label)
                .font(WatchType.captionSemibold)
                .foregroundStyle(WatchTone.secondary)
                .frame(width: 40, alignment: .leading)

            stepButton(systemName: "minus.circle.fill", disabled: value.wrappedValue <= range.lowerBound) {
                value.wrappedValue = max(range.lowerBound, value.wrappedValue - step)
            }
            .accessibilityLabel("Decrease \(label)")

            Text(format(value.wrappedValue))
                .font(WatchType.bodySemibold.monospacedDigit())
                .monospacedDigit()
                .frame(width: 56)

            stepButton(systemName: "plus.circle.fill", disabled: value.wrappedValue >= range.upperBound) {
                value.wrappedValue = min(range.upperBound, value.wrappedValue + step)
            }
            .accessibilityLabel("Increase \(label)")
        }
        .frame(minHeight: rowHeight)
        .padding(.horizontal, 5)
        .background(WatchTone.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: - Generic setup (warmup, rounds, work, rest, cooldown)

    private func genericSetup() -> some View {
        let rowHeight: CGFloat = 44
        return VStack(spacing: 4) {
            setupRow(String(localized: "Warmup"), value: $model.warmupSeconds, range: 0...600, step: 60, format: timeFormat, rowHeight: rowHeight)
            setupRow(String(localized: "Rounds"), value: $model.rounds, range: 1...30, step: 1, format: { "\($0)" }, rowHeight: rowHeight)
            setupRow(String(localized: "Round"), value: $model.workSeconds, range: 5...600, step: 60, format: timeFormat, rowHeight: rowHeight)
            setupRow(String(localized: "Rest"), value: $model.restSeconds, range: 5...600, step: 30, format: timeFormat, rowHeight: rowHeight)
            setupRow(String(localized: "Cooldown"), value: $model.cooldownSeconds, range: 0...600, step: 60, format: timeFormat, rowHeight: rowHeight)
        }
    }

    // MARK: - Helpers

    private func setupRow(_ label: String,
                          value: Binding<Int>,
                          range: ClosedRange<Int>,
                          step: Int,
                          format: @escaping (Int) -> String,
                          rowHeight: CGFloat) -> some View {
        HStack(spacing: 3) {
            Text(label)
                .font(WatchType.captionSemibold)
                .foregroundStyle(WatchTone.secondary)
                .frame(width: 54, alignment: .leading)

            stepButton(systemName: "minus.circle.fill", disabled: value.wrappedValue <= range.lowerBound) {
                value.wrappedValue = clamped(value.wrappedValue - step, range: range)
            }
            .accessibilityLabel("Decrease \(label)")

            Text(format(value.wrappedValue))
                .font(WatchType.bodySemibold.monospacedDigit())
                .monospacedDigit()
                .frame(width: 48)

            stepButton(systemName: "plus.circle.fill", disabled: value.wrappedValue >= range.upperBound) {
                value.wrappedValue = clamped(value.wrappedValue + step, range: range)
            }
            .accessibilityLabel("Increase \(label)")
        }
        .frame(minHeight: rowHeight)
        .padding(.horizontal, 5)
        .background(WatchTone.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func stepButton(systemName: String,
                            disabled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(WatchType.bodySemibold)
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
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
