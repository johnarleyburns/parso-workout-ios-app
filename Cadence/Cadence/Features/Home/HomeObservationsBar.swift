import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Compact Home entry to the cited Observations feed. It sits directly under
/// Yoga, uses the same 52 pt row, and shows only the top observation. The full
/// card — clear all, every suggestion fully expanded, no show more/less — lives in the sheet.
struct HomeObservationsBar: View {
    let suggestions: [HomeSuggestion]
    let onClearAll: () -> Void

    @State private var presented = false
    @State private var expanded = false

    private var presentation: HomeObservationBarPresentation {
        HomeObservationBarPresenter.make(suggestions: suggestions)
    }

    var body: some View {
        Button {
            expanded = false
            presented = true
        } label: {
            row
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(presentation.title))
        .accessibilityValue(Text(presentation.subtitle))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("home.observations")
        .sheet(isPresented: $presented) {
            NavigationStack {
                ScrollView {
                    ObservationsSection(
                        suggestions: suggestions,
                        expanded: $expanded,
                        onClearAll: {
                            onClearAll()
                            expanded = false
                        },
                        allExpanded: true)
                    .padding(.horizontal)
                    .padding(.bottom, CadenceTabBarClearance.scrollContentBottom)
                }
                .navigationTitle("Observations")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        CadenceToolbarIconButton(
                            systemImage: "checkmark",
                            label: "Done",
                            accessibilityIdentifier: "home.observations.done") {
                                presented = false
                            }
                    }
                }
            }
        }
    }

    private var row: some View {
        HStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(CadenceType.bodySemibold)
                .foregroundStyle(.purple)
                .accessibilityHidden(true)
                .frame(minWidth: 38, minHeight: 38)
                .background(.purple.opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(presentation.title)
                    .font(CadenceType.bodySemibold)
                Text(presentation.subtitle)
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1, reservesSpace: false)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(CadenceType.captionSemibold)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 52)
        .padding(.horizontal, 12)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
    }
}
