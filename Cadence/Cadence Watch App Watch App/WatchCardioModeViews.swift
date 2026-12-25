import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 044 / 121–126 — full-height mode choice. Tap a
/// card to configure that mode for the same activity.
struct WatchCardioModeChooser: View {
    let onSteady: () -> Void
    let onIntervals: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Button {
                WatchHaptics.tap()
                onSteady()
            } label: {
                WatchCardioModeCard(
                    title: "Steady state",
                    fill: WatchTone.accentSoft,
                    titleColor: WatchTone.accent) {
                        WatchSteadyStateGlyph()
                    }
            }
            .buttonStyle(.watchTap)
            .accessibilityIdentifier("watch.cardio.mode.steady")
            .accessibilityAddTraits(.isSelected)

            Button {
                WatchHaptics.tap()
                onIntervals()
            } label: {
                WatchCardioModeCard(
                    title: "Intervals",
                    fill: WatchTone.intervalsDeep,
                    titleColor: WatchTone.intervals) {
                        WatchIntervalsGlyph()
                    }
            }
            .buttonStyle(.watchTap)
            .accessibilityIdentifier("watch.cardio.mode.intervals")
        }
    }
}

private struct WatchCardioModeCard<Glyph: View>: View {
    let title: LocalizedStringKey
    let fill: Color
    let titleColor: Color
    @ViewBuilder let glyph: () -> Glyph

    var body: some View {
        VStack(spacing: 8) {
            glyph()
                .frame(height: 26)
            Text(title)
                .watchTitle()
                .foregroundStyle(titleColor)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 64)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(fill))
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct WatchSteadyStateGlyph: View {
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<5, id: \.self) { _ in
                Capsule()
                    .fill(WatchTone.accent)
                    .frame(width: 16, height: 7)
            }
        }
        .accessibilityHidden(true)
    }
}

struct WatchIntervalsGlyph: View {
    private let heights: [CGFloat] = [18, 7, 26, 12, 10]

    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            ForEach(Array(heights.enumerated()), id: \.offset) { _, height in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(WatchTone.intervals)
                    .frame(width: 10, height: height)
            }
        }
        .accessibilityHidden(true)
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
