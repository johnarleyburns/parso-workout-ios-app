import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Shared Cladiron Watch concept vocabulary: dark rounded cards with a leading
/// glyph, a title, an optional value, and a trailing chevron.
struct WatchConceptRow: View {
    let title: LocalizedStringKey
    var icon: String? = nil
    var iconColor: Color = WatchTone.accent
    var fill: Color = WatchTone.surface
    var showsChevron = true
    var trailingText: String? = nil
    var trailingColor: Color = WatchTone.secondary

    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .font(WatchType.bodySemibold)
                    .foregroundStyle(iconColor)
                    .frame(width: 22)
            }
            Text(title)
                .font(WatchType.bodySemibold)
                .foregroundStyle(WatchTone.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let trailingText {
                Text(trailingText)
                    .font(WatchType.bodySemibold)
                    .foregroundStyle(trailingColor)
                    .lineLimit(1)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(WatchTone.secondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(fill))
        .contentShape(Rectangle())
    }
}

struct WatchLinearProgressBar: View {
    let progress: Double
    var tint: Color = WatchTone.accent

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.16))
                Capsule()
                    .fill(tint)
                    .frame(width: max(0, min(1, progress)) * proxy.size.width)
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

/// Square action tiles used by the Set Card and selection rows.
struct WatchSetActionButtonStyle: ButtonStyle {
    var fill: Color = WatchTone.surface
    var foreground: Color = WatchTone.primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(WatchType.title)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 48, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(fill))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// Full-width selectable card row (RPE choices, partners, list menus).
struct WatchMenuCardButtonStyle: ButtonStyle {
    var fill: Color = WatchTone.surface
    var foreground: Color = WatchTone.primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(WatchType.bodySemibold)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(fill))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// Primary white body copy (yoga cues, quiet instructions).
struct WatchConceptBodyText: View {
    let text: String

    var body: some View {
        Text(text)
            .font(WatchType.body)
            .foregroundStyle(WatchTone.primary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Purple "Next pose" label above the following pose name.
struct WatchConceptNextPoseView: View {
    let name: String

    var body: some View {
        VStack(spacing: 1) {
            Text("Next pose")
                .font(WatchType.captionSemibold)
                .foregroundStyle(WatchTone.yoga)
            Text(name)
                .font(WatchType.bodyBold)
                .foregroundStyle(WatchTone.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Five-segment heart-rate zone bar (active segments green).
struct WatchZoneSegmentsBar: View {
    let zone: Int?

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...5, id: \.self) { segment in
                Capsule()
                    .fill(segment <= (zone ?? 0) ? WatchTone.accent : Color.white.opacity(0.16))
                    .frame(maxWidth: .infinity, minHeight: 6, maxHeight: 6)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Large centered exercise/screen title using the shared type token.
struct WatchConceptTitleText: View {
    let text: String

    var body: some View {
        Text(text)
            .font(WatchType.title)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Compact semibold label (back chrome, inline values).
struct WatchConceptLabelText: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .font(WatchType.bodySemibold)
    }
}

/// Secondary caption used for exercise subtitles and helper labels.
struct WatchConceptCaptionText: View {
    let text: String
    var color: Color = WatchTone.secondary

    var body: some View {
        Text(text)
            .font(WatchType.caption)
            .foregroundStyle(color)
    }
}

struct WatchConceptBodyBoldText: View {
    let text: String

    var body: some View {
        Text(text)
            .font(WatchType.bodyBold)
    }
}

/// "Next · Rest 0:10" preview line under the interval progress bar.
struct WatchConceptNextPhaseLine: View {
    let label: String
    let duration: String

    var body: some View {
        HStack(spacing: 0) {
            Text("Next")
            Text(verbatim: " · \(label) \(duration)")
        }
        .font(WatchType.caption)
        .foregroundStyle(WatchTone.secondary)
        .lineLimit(1)
    }
}

/// Large green mode title used by the single-card cardio setup choice.
struct WatchConceptAccentTitleText: View {
    let text: String

    var body: some View {
        Text(text)
            .font(WatchType.title)
            .foregroundStyle(WatchTone.accent)
    }
}

/// Exercise subtitle "Equipment · Muscle" shared by Find results and preview.
enum WatchExerciseSubtitlePresenter {
    static func text(for entry: ExerciseCatalogEntry) -> String {
        var parts: [String] = []
        if let equipment = entry.equipmentValue?.displayName, !equipment.isEmpty {
            parts.append(equipment)
        }
        if let muscle = entry.summaryMuscleGroups.first?.displayName, !muscle.isEmpty {
            parts.append(muscle)
        }
        return parts.joined(separator: " · ")
    }
}
