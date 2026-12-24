import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// This Week page (swipe left from Today): three concentric activity-style rings — outer Strength
/// sets, middle Cardio minutes, inner Yoga minutes — with text labels, so colour is never the only signal.
struct WatchWeekView: View {
    let summary: WatchSync.WeekSummary?
    var overlays: [WatchWeekLocalOverlay] = []
    var currentWeekKey: String
    /// Page-style TabView builds every page eagerly. Keep the expensive ring
    /// geometry off the Today page until this page is actually visible.
    var isActive: Bool = true

    /// The same clear space above and below the rings.
    private static let ringGap: CGFloat = 8

    private var rings: [WatchWeekRing] {
        WatchWeekRings.rings(baseline: summary, overlays: overlays, currentWeekKey: currentWeekKey)
    }

    @ViewBuilder
    var body: some View {
        if isActive {
            content
        } else {
            Color.clear
        }
    }

    private var content: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width * 0.58, proxy.size.height * 0.44)
            let rings = self.rings
            ScrollView {
                VStack(spacing: Self.ringGap) {
                    ZStack {
                        ring(rings[0], diameter: side, lineWidth: side * 0.11, tint: WatchTone.intervals)
                        ring(rings[1], diameter: side * 0.72, lineWidth: side * 0.11, tint: WatchTone.accent)
                        ring(rings[2], diameter: side * 0.44, lineWidth: side * 0.11, tint: WatchTone.yoga)
                    }
                    // Includes the outer half of the stroke, so the gaps are real.
                    .frame(width: side * 1.11, height: side * 1.11)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                    VStack(spacing: 6) {
                        legendRow(rings[0], title: String(localized: "Strength"),
                                  valueText: "\(rings[0].displayValue) \(String(localized: "sets"))",
                                  tint: WatchTone.intervals, unit: String(localized: "Sets"))
                        legendRow(rings[1], title: String(localized: "Cardio"),
                                  valueText: "\(rings[1].displayValue) \(String(localized: "min"))",
                                  tint: WatchTone.accent, unit: String(localized: "Min"))
                        legendRow(rings[2], title: String(localized: "Yoga"),
                                  valueText: "\(rings[2].displayValue) \(String(localized: "min"))",
                                  tint: WatchTone.yoga, unit: String(localized: "Min"))
                    }
                }
                .padding(.horizontal, 8)
                .padding(.top, Self.ringGap)
                .padding(.bottom, 6)
            }
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("This Week", showsBack: false)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("watch.thisWeek")
    }

    private func ring(_ ring: WatchWeekRing, diameter: CGFloat, lineWidth: CGFloat,
                      tint: Color) -> some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.14), lineWidth: lineWidth)
            Circle().trim(from: 0, to: min(1, max(0, ring.progress)))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: diameter, height: diameter)
    }

    private func legendRow(_ ring: WatchWeekRing, title: String, valueText: String,
                           tint: Color, unit: String) -> some View {
        let remaining = Int(max(0, ring.target - ring.value).rounded())
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .watchBodySemibold()
                .foregroundStyle(WatchTone.primary)
            Spacer(minLength: 4)
            Text(valueText)
                .watchBodySemibold()
                .monospacedDigit()
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(title): \(ring.displayValue) \(unit) this week"))
        .accessibilityValue(Text(Self.toneText(ring.tone))
            + Text(verbatim: " · ") + Text("\(remaining) \(unit) remaining"))
        .accessibilityIdentifier("watch.week.remaining.\(ring.kind.rawValue)")
    }

    static func color(_ tone: WatchWeekRingTone, cardio: Bool = false) -> Color {
        let role: WeeklySetTintRole = switch tone {
        case .red: .red
        case .yellow: .yellow
        case .lightGreen: .lightGreen
        case .green: .green
        }
        let rgb = WeeklyActivityPalette.color(role, cardio: cardio)
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    static func toneText(_ tone: WatchWeekRingTone) -> String {
        switch tone {
        case .red: String(localized: "None yet")
        case .yellow: String(localized: "Below minimum")
        case .lightGreen: String(localized: "Between minimum and upper limit")
        case .green: String(localized: "At or above upper limit")
        }
    }
}
