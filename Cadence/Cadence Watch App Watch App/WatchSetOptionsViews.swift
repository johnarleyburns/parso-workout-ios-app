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
    var showsEffort: Bool = true
    let onEffort: () -> Void
    /// Who is up next, when more than one person is lifting.
    var nextLifter: String?
    var onNextLifter: () -> Void = {}
    let onSetType: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                if showsEffort {
                    Button {
                        WatchHaptics.tap()
                        onEffort()
                    } label: {
                        WatchTitleSubtitleCard(
                            title: String(localized: "Effort"),
                            subtitle: effortText ?? String(localized: "RPE / RIR"))
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watchSet.options.effort")
                }

                Button {
                    WatchHaptics.tap()
                    onSetType()
                } label: {
                    WatchTitleSubtitleCard(
                        title: String(localized: "Set type"),
                        subtitle: setTypeTitle)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchSet.options.setType")
                if let nextLifter {
                    Button {
                        WatchHaptics.tap()
                        onNextLifter()
                    } label: {
                        WatchTitleSubtitleCard(title: String(localized: "Switch lifter"), subtitle: nextLifter)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watchSet.options.nextLifter")
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchSet.options.dismiss")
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
                    .buttonStyle(.watchTap)
                    .accessibilityAddTraits(choice == selected ? .isSelected : [])
                    .accessibilityIdentifier("watchSet.type.\(choice.rawValue)")
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchSet.type.dismiss")
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Set type")
    }
}
