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
                YogaHomeView(onFinish: { presented = false })
            }
        }
    }

    private var card: some View {
        HStack(spacing: 12) {
            Image(systemName: "figure.yoga")
                .font(CadenceType.bodySemibold)
                .foregroundStyle(.purple)
                .accessibilityHidden(true)
                .frame(width: 38, height: 38)
                .background(.purple.opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text("Yoga")
                    .font(CadenceType.bodySemibold)
                Text("Breath, mobility, and recovery")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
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
                YogaHomeView(onFinish: { presented = false })
            }
        }
    }
}
