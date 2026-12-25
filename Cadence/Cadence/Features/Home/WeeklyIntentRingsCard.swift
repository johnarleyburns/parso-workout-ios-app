import SwiftUI
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// A compact, determinate weekly activity display. Strength is the outer ring,
/// cardio the middle ring, and yoga the inner ring.
struct WeeklyIntentRingsCard: View {
    let display: WeeklyIntentDisplay
    @Binding var tabSelection: RootTabView.Tab
    /// Compact: just the rings, sized for the This Week band. The labelled rows
    /// live beside it instead of under it.
    var compact: Bool = false
    @ScaledMetric(relativeTo: .title) private var ringDiameter: CGFloat = 148

    private var diameter: CGFloat {
        compact ? CGFloat(ThisWeekCompactPresentation.ringDiameter) : ringDiameter
    }

    var body: some View {
        if compact {
            ZStack {
                ring(display.strengthRing, style: .strength, diameter: diameter, lineWidth: max(6, diameter * 0.12))
                ring(display.cardioRing, style: .cardio, diameter: diameter * 0.66, lineWidth: max(6, diameter * 0.12))
                ring(display.yogaRing, style: .yoga, diameter: diameter * 0.42, lineWidth: max(6, diameter * 0.12))
            }
            .frame(width: diameter, height: diameter)
            .accessibilityHidden(true)
        } else {
            fullBody
        }
    }

    private var fullBody: some View {
        // The card owns the Today page's free vertical space: the gauge is
        // centred in the area above the legends, and the Strength/Cardio/Yoga
        // labels stay pinned to the card's bottom edge.
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ZStack {
                ring(display.strengthRing, style: .strength, diameter: ringDiameter, lineWidth: max(8, ringDiameter * 0.11))
                ring(display.cardioRing, style: .cardio, diameter: ringDiameter * 0.66, lineWidth: max(8, ringDiameter * 0.11))
                ring(display.yogaRing, style: .yoga, diameter: ringDiameter * 0.42, lineWidth: max(8, ringDiameter * 0.11))
            }
            .frame(width: ringDiameter, height: ringDiameter)
            .accessibilityHidden(true)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                legend(display.strengthRing, title: String(localized: "Strength"),
                       identifierPrefix: "strengthRing", style: .strength) { tabSelection = .strength }
                legend(display.cardioRing, title: String(localized: "Cardio"),
                       identifierPrefix: "cardioRing", style: .cardio) { tabSelection = .cardio }
                legend(display.yogaRing, title: String(localized: "Yoga"),
                       identifierPrefix: "yogaRing", style: .yoga, onTap: nil)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private enum RingStyle { case strength, cardio, yoga }

    private func ring(_ ring: WeeklyIntentRingDisplay, style: RingStyle, diameter: CGFloat, lineWidth: CGFloat) -> some View {
        let color = activityColor(ring.tintRole, style: style)
        return ZStack {
            Circle().stroke(color.opacity(0.25), lineWidth: lineWidth)
            Circle().trim(from: 0, to: ring.normalizedProgress)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: diameter, height: diameter)
    }

    private func activityColor(_ role: WeeklySetTintRole, style: RingStyle) -> Color {
        switch style {
        case .strength: WeeklyActivityTint.color(role, cardio: false)
        case .cardio: WeeklyActivityTint.color(role, cardio: true)
        case .yoga: WeeklyActivityTint.yoga(role)
        }
    }

    /// The ring's own color for text. On a light background it is darkened,
    /// same hue, just enough to read.
    static func ringColor(_ kind: ThisWeekLegendKind, _ role: WeeklySetTintRole) -> Color {
        let ring = switch kind {
        case .strength: WeeklyActivityPalette.color(role, cardio: false)
        case .cardio: WeeklyActivityPalette.color(role, cardio: true)
        case .yoga: WeeklyActivityPalette.yoga(role)
        }
        return Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? ring.legibleOnDark : ring.legibleOnLight
            return UIColor(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        })
    }

    @ViewBuilder
    private func legend(_ ring: WeeklyIntentRingDisplay, title: String, identifierPrefix: String,
                        style: RingStyle, onTap: (() -> Void)? = nil) -> some View {
        if let onTap {
            Button(action: onTap) {
                legendLabel(ring, title: title, style: style)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(ring.accessibilityLabel)
            .accessibilityValue(ring.accessibilityValue)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("home.weeklyIntent.\(identifierPrefix)")
        } else {
            legendLabel(ring, title: title, style: style)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(ring.accessibilityLabel)
                .accessibilityValue(ring.accessibilityValue)
                .accessibilityIdentifier("home.weeklyIntent.\(identifierPrefix)")
        }
    }

    private func legendLabel(_ ring: WeeklyIntentRingDisplay, title: String,
                             style: RingStyle) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(CadenceType.captionSemibold)
                .foregroundStyle(activityColor(ring.tintRole, style: style))
            Text(ring.valueText)
                .font(CadenceType.bodySemibold.monospacedDigit())
                .foregroundStyle(activityColor(ring.tintRole, style: style))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
}
