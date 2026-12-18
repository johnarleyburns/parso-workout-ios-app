import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

enum WatchSetTypeChoice: String, CaseIterable, Identifiable {
    case warmup, working, drop
    var id: String { rawValue }

    var title: String {
        switch self {
        case .warmup: String(localized: "Warm-up")
        case .working: String(localized: "Working")
        case .drop: String(localized: "Drop set")
        }
    }
}

/// Cladiron Watch v4 screen 100 — Set options opened from the exercise title.
struct WatchSetOptionsView: View {
    let effortText: String?
    let setTypeTitle: String
    let onEffort: () -> Void
    let onSetType: () -> Void
    let onExerciseInfo: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Button {
                    WatchHaptics.tap()
                    onEffort()
                } label: {
                    WatchTitleSubtitleCard(
                        title: "Effort",
                        subtitle: effortText ?? String(localized: "RPE / RIR"))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchSet.options.effort")

                Button {
                    WatchHaptics.tap()
                    onSetType()
                } label: {
                    WatchTitleSubtitleCard(
                        title: "Set type",
                        subtitle: setTypeTitle)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchSet.options.setType")

                Button {
                    WatchHaptics.tap()
                    onExerciseInfo()
                } label: {
                    WatchTitleSubtitleCard(
                        title: "Exercise info",
                        showsChevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchSet.exerciseInfo")
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Set options")
    }
}

/// Cladiron Watch v4 screen 101 — Choose set type.
struct WatchSetTypeView: View {
    let selected: WatchSetTypeChoice
    let onSelect: (WatchSetTypeChoice) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(WatchSetTypeChoice.allCases) { choice in
                    Button {
                        WatchHaptics.tap()
                        onSelect(choice)
                        dismiss()
                    } label: {
                        WatchTitleSubtitleCard(
                            title: choice.title,
                            fill: choice == selected ? WatchTone.accentSoft : WatchTone.surface,
                            showsChevron: choice != selected,
                            showsCheck: choice == selected,
                            titleColor: choice == selected ? WatchTone.accent : WatchTone.primary
)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(choice == selected ? .isSelected : [])
                    .accessibilityIdentifier("watchSet.type.\(choice.rawValue)")
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Set type")
    }
}
