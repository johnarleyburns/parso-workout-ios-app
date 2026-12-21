import SwiftUI

/// Home entry to the built-in fydb++ yoga catalog. Yoga stays outside the
/// strength/cardio start list so it never counts toward either activity.
struct YogaHomeEntryCard: View {
    @State private var presented = false

    var body: some View {
        Button {
            presented = true
        } label: {
            card
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.yoga")
        .fullScreenCover(isPresented: $presented) {
            NavigationStack {
                YogaStartView(onFinish: { presented = false })
            }
        }
    }

    private var card: some View {
        HStack(spacing: CadenceTheme.rowGap) {
            Image(systemName: "figure.yoga")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.yoga)
                .accessibilityHidden(true)
                .frame(width: CadenceTheme.rowIconColumn)
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text("Yoga")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Text("Breath, mobility, and recovery")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
        .contentShape(Rectangle())
        .cadenceCard()
    }
}


/// This Week's Yoga legend row opens the same full-screen Yoga flow as Home.
struct YogaWeekRow<RowLabel: View>: View {
    private let label: RowLabel
    @State private var presented = false

    init(@ViewBuilder label: () -> RowLabel) {
        self.label = label()
    }

    var body: some View {
        Button {
            presented = true
        } label: {
            label
        }
        .buttonStyle(.plain)
        .fullScreenCover(isPresented: $presented) {
            NavigationStack {
                YogaStartView(onFinish: { presented = false })
            }
        }
    }
}
