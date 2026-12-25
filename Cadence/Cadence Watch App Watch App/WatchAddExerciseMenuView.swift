import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 Add exercise chooser (screen 006): Find Exercise,
/// Coach's Pick, Custom exercise. Find still jumps straight to a focused
/// search surface.
struct WatchAddExerciseMenuView: View {
    let existingNames: [String]
    let onFind: () -> Void
    let onCoach: () -> Void
    let onCreateCustom: (String, WatchCustomExerciseMuscleAttribution) -> WatchExerciseAddResult
    let onBack: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var showingCustom = false
    @State private var customName = ""
    @State private var customAttribution = WatchCustomExerciseMuscleAttribution()
    @State private var feedback: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Button {
                    WatchHaptics.tap()
                    dismiss()
                    onFind()
                } label: {
                    WatchTitleSubtitleCard(
                        title: String(localized: "Find Exercise"),
                        icon: "magnifyingglass",
                        iconColor: WatchTone.accent,
                        fill: WatchTone.accentSoft,
                        showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchAddExercise.menu.find")

                Button {
                    WatchHaptics.tap()
                    dismiss()
                    onCoach()
                } label: {
                    WatchTitleSubtitleCard(title: String(localized: "Coach's Pick"), showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchAddExercise.menu.coach")

                Button {
                    WatchHaptics.tap()
                    feedback = nil
                    customName = ""
                    customAttribution = WatchCustomExerciseMuscleAttribution()
                    showingCustom = true
                } label: {
                    WatchTitleSubtitleCard(title: String(localized: "Custom exercise"), showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchAddExercise.menu.custom")
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchAddExercise.menu.dismiss")
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Add exercise")
        .sheet(isPresented: $showingCustom) {
            NavigationStack {
                WatchCustomExerciseForm(
                    name: $customName,
                    attribution: $customAttribution,
                    feedback: feedback,
                    onCreate: {
                        let result = onCreateCustom(customName, customAttribution)
                        let outcome = WatchExerciseAddPresenter.outcome(for: result)
                        switch outcome.feedback {
                        case .success: WatchHaptics.success()
                        case .failure: WatchHaptics.failure()
                        }
                        if outcome.returnsToPlan {
                            showingCustom = false
                            dismiss()
                        } else {
                            feedback = outcome.message
                        }
                    },
                    onBack: { showingCustom = false })
            }
        }
        .accessibilityIdentifier("watchAddExercise.menu")
    }
}
