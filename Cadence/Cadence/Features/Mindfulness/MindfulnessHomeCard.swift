import SwiftUI

/// Home entry to the built-in fydb++ yoga catalog. Mindfulness stays outside
/// the strength/cardio start list so it never counts toward either activity.
struct MindfulnessHomeCard: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "figure.yoga")
                .font(.body.weight(.semibold))
                .foregroundStyle(.purple)
                .frame(width: 38, height: 38)
                .background(.purple.opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text("Mindfulness")
                    .font(.subheadline.weight(.semibold))
                Text("Yoga routines for breath, mobility, and recovery")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .frame(minHeight: 52)
        .padding(.horizontal, 12)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
    }
}
