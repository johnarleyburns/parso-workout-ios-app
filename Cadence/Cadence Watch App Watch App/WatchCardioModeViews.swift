import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Steady state or Intervals, side by side at the top of the start page. Where a
/// language needs more room they stack.
struct WatchCardioModePicker: View {
    let mode: CardioTrainingMode
    let onPick: (CardioTrainingMode) -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) { choices(wraps: false) }
            VStack(spacing: 4) { choices(wraps: true) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Training mode"))
    }

    @ViewBuilder
    private func choices(wraps: Bool) -> some View {
        choice(.steady, title: "Steady state", identifier: "watch.cardio.mode.steady", wraps: wraps)
        choice(.intervals, title: "Intervals", identifier: "watch.cardio.mode.intervals", wraps: wraps)
    }

    private func choice(_ option: CardioTrainingMode, title: LocalizedStringKey,
                        identifier: String, wraps: Bool) -> some View {
        let selected = mode == option
        return Button {
            WatchHaptics.tap()
            onPick(option)
        } label: {
            Text(title)
                .watchCaptionSemibold()
                .fixedSize(horizontal: !wraps, vertical: true)
                .foregroundStyle(selected ? WatchTone.accentInk : WatchTone.primary)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(selected ? WatchTone.accent : WatchTone.surface))
                .contentShape(Capsule())
        }
        .buttonStyle(.watchTap)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// Cladiron Watch v4 screens 124 / 139–141 — Boxing skips the mode picker and
/// opens rounds/work/rest directly.
struct WatchBoxingSetupScreen: View {
    let onStart: (IntervalPlan) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var rounds = 8
    @State private var roundMinutes = 3
    @State private var restSeconds = 60
    @State private var showingRounds = false

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                HStack(spacing: 4) {
                    Text("Rounds")
                        .watchBodySemibold()
                        .foregroundStyle(WatchTone.primary)
                        .fixedSize(horizontal: true, vertical: false)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        WatchHaptics.tap()
                        showingRounds = true
                    } label: {
                        Text("Set")
                            .watchBodyBold()
                            .foregroundStyle(WatchTone.canvas)
                            .frame(width: 46, height: 46)
                            .background(Circle().fill(WatchTone.primary))
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("boxing.rounds.set")
                    .accessibilityLabel(Text("Set rounds"))
                    Text(verbatim: "\(rounds)")
                        .watchBodyBoldMonospaced()
                        .foregroundStyle(WatchTone.accentInk)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(WatchTone.accent))
                        .accessibilityIdentifier("boxing.rounds")
                        .accessibilityLabel(Text("Rounds, \(rounds)"))
                }
                .frame(maxWidth: .infinity, minHeight: 48)

                boxingChoiceRow(
                    title: "Work",
                    options: [(2, "2m"), (3, "3m")],
                    selection: $roundMinutes,
                    identifier: "boxing.work")
                boxingChoiceRow(
                    title: "Rest",
                    options: [(30, "30s"), (60, "60s")],
                    selection: $restSeconds,
                    identifier: "boxing.rest")

                WatchStrapRow()

                Button {
                    WatchHaptics.tap()
                    let model = IntervalSetupModel(kind: "boxing")
                    model.rounds = rounds
                    model.boxingRoundMinutes = roundMinutes
                    model.boxingRestSeconds = restSeconds
                    onStart(model.boxingIntervalPlan())
                    dismiss()
                } label: {
                    Text("Start")
                        .watchBodyBold()
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .accessibilityIdentifier("intervalSetup.start")

                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("boxingSetup.dismiss")
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Boxing")
        .sheet(isPresented: $showingRounds) {
            NavigationStack {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 6) {
                        ForEach(1...20, id: \.self) { value in
                            Button {
                                WatchHaptics.tap()
                                rounds = value
                                showingRounds = false
                            } label: {
                                Text(verbatim: "\(value)")
                                    .watchBodyBoldMonospaced()
                                    .foregroundStyle(rounds == value ? WatchTone.accent : WatchTone.primary)
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(rounds == value ? WatchTone.accentSoft : WatchTone.surface))
                            }
                            .buttonStyle(.watchTap)
                            .accessibilityAddTraits(rounds == value ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    WatchBackButton { showingRounds = false }
                        .padding(.horizontal, 6)
                        .padding(.bottom, 4)
                        .accessibilityIdentifier("boxingRounds.dismiss")
                }
                .background(WatchTone.canvas.ignoresSafeArea())
                .watchScreenTitle("Rounds", showsBack: false)
            }
        }
    }

    private func boxingChoiceRow(title: LocalizedStringKey, options: [(Int, String)],
                                 selection: Binding<Int>, identifier: String) -> some View {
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
                .accessibilityLabel(Text(verbatim: option.1))
                .accessibilityIdentifier("\(identifier).\(option.0)")
            }
        }
        .frame(maxWidth: .infinity, minHeight: 48)
    }
}
