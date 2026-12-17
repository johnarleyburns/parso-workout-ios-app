import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// This Week page (swipe left from Today): two concentric activity-style rings — outer Strength
/// sets, inner Cardio minutes — with text labels, so colour is never the only signal.
struct WatchWeekView: View {
    let summary: WatchSync.WeekSummary?
    var overlays: [WatchWeekLocalOverlay] = []
    var currentWeekKey: String
    /// Page-style TabView builds every page eagerly. Keep the expensive ring
    /// geometry off the Today page until this page is actually visible.
    var isActive: Bool = true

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
            let side = min(proxy.size.width * 0.82, proxy.size.height * 0.48)
            let rings = self.rings
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ZStack {
                        ring(rings[0], diameter: side, lineWidth: max(8, side * 0.11))
                        ring(rings[1], diameter: side * 0.62, lineWidth: max(8, side * 0.11))
                    }
                    .frame(width: side, height: side)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        legend(rings[0], unit: String(localized: "Sets"), title: String(localized: "Strength"))
                        legend(rings[1], unit: String(localized: "Min"), title: String(localized: "Cardio"))
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("This Week")
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("watch.thisWeek")
    }

    private func ring(_ ring: WatchWeekRing, diameter: CGFloat, lineWidth: CGFloat) -> some View {
        ZStack {
            Circle().stroke(Self.color(ring.tone, cardio: ring.kind == .cardio).opacity(0.25), lineWidth: lineWidth)
            Circle().trim(from: 0, to: ring.progress)
                .stroke(Self.color(ring.tone, cardio: ring.kind == .cardio), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: diameter, height: diameter)
    }

    private func legend(_ ring: WatchWeekRing, unit: String, title: String) -> some View {
        let tint = Self.color(ring.tone, cardio: ring.kind == .cardio)
        let remaining = Int(max(0, ring.target - ring.value).rounded())
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Circle().fill(tint).frame(width: 7, height: 7)
                Text(title)
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(tint)
                Spacer(minLength: 4)
                Text("\(ring.displayValue)")
                    .font(WatchType.title)
                    .monospacedDigit()
                    .foregroundStyle(tint)
                Text(unit)
                    .foregroundStyle(WatchTone.secondary)
            }
            Text(Self.toneText(ring.tone))
                .foregroundStyle(WatchTone.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(remaining) \(unit) remaining")
                .foregroundStyle(WatchTone.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("watch.week.remaining.\(ring.kind.rawValue)")
        }
        .font(WatchType.caption)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(title): \(ring.displayValue) \(unit) this week"))
        .accessibilityValue(Text(Self.toneText(ring.tone))
            + Text(verbatim: " · ") + Text("\(remaining) \(unit) remaining"))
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
