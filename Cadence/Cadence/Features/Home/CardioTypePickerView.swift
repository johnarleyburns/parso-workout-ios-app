import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// All activities (SPEC §4.8): the complete ordered activity catalog reached
/// from Home's All activities link and the Cardio start Activity row. Every
/// entry path uses this same list.
struct CardioTypePickerView: View {
    let onSelect: (WorkoutType) -> Void
    let onOther: (String, Bool, CardioTrainingMode, String) -> Void
    var onRace: (PhoneRaceSetup) -> Void = { _ in }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                HStack {
                    CadenceCircleButton(systemImage: "chevron.down", label: "Close",
                                        accessibilityIdentifier: "allActivities.close") {
                        close()
                    }
                    Spacer(minLength: 0)
                }
                Text("All activities")
                    .cadenceFont(.screenTitle)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("allActivities.title")
                RedesignGroupedCard {
                    let activities = RedesignCardioStartPresenter.activities
                    ForEach(Array(activities.enumerated()), id: \.element.id) { index, activity in
                        activityRow(activity)
                        // Swim, bike and run together, next to its sports.
                        if activity.id == "swim" {
                            Divider().overlay(CadenceTheme.separator)
                            NavigationLink {
                                RaceSetupView(onStart: onRace)
                            } label: {
                                rowLabel(MultisportResult.name(.triathlon))
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("allActivities.triathlon")
                        }
                        if index < activities.count - 1 {
                            Divider().overlay(CadenceTheme.separator)
                        }
                    }
                }
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .padding(.bottom, CadenceTheme.pageBottomInset)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(CadenceTheme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityIdentifier("allActivities.screen")
    }

    @Environment(\.dismiss) private var dismiss

    private func close() {
        dismiss()
    }

    @ViewBuilder
    private func activityRow(_ activity: RedesignCardioActivity) -> some View {
        switch activity.kind {
        case .custom:
            NavigationLink {
                OtherCardioEntryView(onStart: onOther)
            } label: {
                rowLabel(activity.title)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("allActivities.custom")
        case .cardio(let type):
            Button {
                Haptics.selection()
                if let workoutType = WorkoutType(cardioType: type) {
                    onSelect(workoutType)
                } else {
                    onSelect(.other)
                }
            } label: {
                rowLabel(activity.title)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("allActivities.\(activity.id)")
        }
    }

    private func rowLabel(_ title: String) -> some View {
        HStack(spacing: 8) {
            Text(verbatim: title)
                .cadenceFont(.bodyMedium)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .contentShape(Rectangle())
    }
}
