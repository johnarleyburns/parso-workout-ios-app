import SwiftUI
import WatchKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

// Watch redesign (plans/watch-redesign/2026-09-30/DESIGN.md §3): the Cladiron watch kit — the same
// component vocabulary as the Platterhead/Voxglass Watch Listening Kit, tuned for training.

enum WatchTone {
    /// Cladiron green accent (cards, selected rows, primary actions).
    static let accent = Color(red: 66 / 255, green: 223 / 255, blue: 137 / 255)
    static let accentInk = Color.black
    static let accentSoft = Color(red: 15 / 255, green: 45 / 255, blue: 33 / 255)
    /// Filled confirmation action: green fill with black glyph.
    static let confirmation = Color(red: 66 / 255, green: 223 / 255, blue: 137 / 255)
    /// `CadenceTheme.achievement` — PRs only.
    static let gold = Color(red: 0.95, green: 0.66, blue: 0.23)
    static let heart = Color(red: 255 / 255, green: 82 / 255, blue: 102 / 255)
    static let attention = Color.orange
    /// Black canvas; custom cards/buttons use #212126.
    static let canvas = Color.black
    static let buttonBackground = Color(red: 33 / 255, green: 33 / 255, blue: 38 / 255)
    static let surface = buttonBackground
    static let surfaceRaised = Color(red: 43 / 255, green: 43 / 255, blue: 49 / 255)
    static let primary = Color.white
    static let secondary = Color(red: 184 / 255, green: 186 / 255, blue: 193 / 255)
    /// Phase accents are icons/rules only (warm-up, cool-down, yoga).
    static let warmUp = Color(red: 255 / 255, green: 159 / 255, blue: 10 / 255)
    static let coolDown = Color(red: 100 / 255, green: 210 / 255, blue: 255 / 255)
    static let yoga = Color(red: 207 / 255, green: 149 / 255, blue: 255 / 255)
    static let yogaDeep = Color(red: 35 / 255, green: 21 / 255, blue: 55 / 255)
    static let accentBright = accent
    static let accentGradient = LinearGradient(colors: [accent, accent], startPoint: .top, endPoint: .bottom)
    /// Cool secondary treatment for cardio actions (never PR gold / attention orange).
    static let cardio = Color(red: 86 / 255, green: 200 / 255, blue: 255 / 255)
    static let cardioDeep = Color(red: 10 / 255, green: 33 / 255, blue: 45 / 255)
    static let intervals = Color(red: 255 / 255, green: 172 / 255, blue: 63 / 255)
    static let intervalsDeep = Color(red: 43 / 255, green: 31 / 255, blue: 14 / 255)
    static let readyGradient = LinearGradient(colors: [buttonBackground, buttonBackground], startPoint: .top, endPoint: .bottom)
    static let restGradient = LinearGradient(colors: [buttonBackground, buttonBackground], startPoint: .top, endPoint: .bottom)
    static let ringGradient = AngularGradient(colors: [accent, accent], center: .center)
}

/// §3 `MetricField`: one big number with its unit; outlined while it owns the Crown. Tapping selects
/// the value, so the visible +/- controls and the Crown always adjust the same number.
struct WatchMetricField: View {
    let value: String
    let unit: String
    let isFocused: Bool
    let accessibilityName: Text
    let hint: Text
    let onFocus: () -> Void
    var onDoubleTap: (() -> Void)? = nil
    @State private var taps = WatchDoubleTapDetector()

    private var metricValue: some View {
        Text(value)
            .watchTitle()
            .monospacedDigit()
            .lineLimit(1)
            .layoutPriority(2)
    }

    private var metricUnit: some View {
        Text(unit)
            .watchCaptionSemibold()
            .foregroundStyle(WatchTone.secondary)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .layoutPriority(1)
    }

    var body: some View {
        // Every tap selects at once; a quick second one opens direct entry. A
        // separate double-tap gesture made the button wait or miss single taps.
        Button {
            onFocus()
            if taps.isSecondTap(at: Date()) { onDoubleTap?() }
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 2) { metricValue; metricUnit }
                VStack(alignment: .center, spacing: 0) { metricValue; metricUnit }
            }
            .padding(.horizontal, 6)
            .padding(.top, 1)
            .padding(.bottom, 0)
            .frame(maxWidth: .infinity, minHeight: CGFloat(WatchSetEntryPresentation.metricFieldMinHeight))
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isFocused ? WatchTone.accentSoft : WatchTone.buttonBackground))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isFocused ? WatchTone.accent : Color.clear, lineWidth: 2))
            .contentShape(Rectangle())
        }
        .buttonStyle(.watchTap)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(Text("\(value) \(unit)"))
        .accessibilityHint(hint)
        .accessibilityAddTraits(isFocused ? .isSelected : [])
    }
}

/// Every custom-drawn Watch button. The whole label rectangle takes the tap,
/// gaps included, and the press shows at once, so one touch is always enough
/// and always visible. The system plain style only took taps on drawn pixels.
struct WatchTapStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}

extension ButtonStyle where Self == WatchTapStyle {
    static var watchTap: WatchTapStyle { WatchTapStyle() }
}

/// One capsule vocabulary for every Watch action. Both sizes clear the
/// 44 pt touch target; `small` only changes the type role.
struct WatchPillStyle: ButtonStyle {
    enum Kind { case primary, secondary, destructive, light, cardio }
    var kind: Kind = .primary
    var small = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(small ? WatchType.captionBold : WatchType.bodyBold)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 6)
            .background(Capsule().fill(fill))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }

    private var foreground: Color {
        switch kind {
        case .primary: .black
        case .secondary: WatchTone.primary
        case .destructive: .red
        case .light: .black
        case .cardio: WatchTone.primary
        }
    }

    private var fill: Color {
        switch kind {
        case .primary: WatchTone.confirmation
        case .secondary: WatchTone.buttonBackground
        case .destructive: Color.red.opacity(0.18)
        case .light: .white
        case .cardio: WatchTone.cardio
        }
    }
}

/// Shared bottom dismiss action replacing every top-toolbar back chevron.
/// Pages present it at the bottom of the face as a large full-width button.
struct WatchBackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Dismiss", systemImage: "xmark")
        }
        .buttonStyle(WatchPillStyle(kind: .secondary))
        .accessibilityLabel(Text("Dismiss"))
        .accessibilityIdentifier("watch.back")
    }
}

/// §3 `CitationChip`: "ⓘ The science ›" → the citation card. Never a raw id (HARD RULE).
struct WatchCoachLineView: View {
    let line: WatchCoachLine
    @State private var showingCitation = false

    var body: some View {
        VStack(spacing: 2) {
            Text(line.text)
                .watchCaption()
                .foregroundStyle(WatchTone.accent)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if !citations.isEmpty {
                Button { showingCitation = true } label: {
                    Label("The science", systemImage: "info.circle").watchCaptionSemibold()
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.watchTap)
                .foregroundStyle(WatchTone.accent)
                .accessibilityIdentifier("watch.coach.science")
            }
        }
        .sheet(isPresented: $showingCitation) {
            NavigationStack { WatchCitationCard(claim: line.text, citations: citations) }
        }
    }

    private var citations: [Citation] { line.citationIDs.compactMap(CitationRegistry.citation(forId:)) }
}

/// §5 C3: the claim, then each source's authors, year and title; full reading hands off to iPhone.
struct WatchCitationCard: View {
    let claim: String
    let citations: [Citation]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(citations) { citation in
                    VStack(alignment: .leading, spacing: 4) {
                        WatchTitleSubtitleCard(
                            title: citation.title,
                            subtitle: "\(citation.authors) · \(citation.year) · \(citation.source)")
                        if let url = URL(string: citation.url) {
                            Link(destination: url) {
                                Label("Open source", systemImage: "safari")
                                    .watchCaptionSemibold()
                                    .foregroundStyle(WatchTone.cardio)
                                    .frame(maxWidth: .infinity, minHeight: 32)
                            }
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("watchCitation.\(citation.id)")
                    .userActivity("guru.parso.cladiron.citation") { activity in
                        activity.isEligibleForHandoff = true
                        activity.webpageURL = URL(string: citation.url)
                    }
                }
                Text(claim)
                    .watchCaption()
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Open on iPhone from the App Switcher to read the paper.")
                    .watchCaption()
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchCitation.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Sources")
    }
}

/// §3 `ReceiptRow`: a destination and its real state.
struct WatchReceiptRow: View {
    let title: LocalizedStringKey
    let state: WatchSaveReceipt.State

    var body: some View {
        HStack(spacing: 8) {
            icon.frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).watchBodySemibold()
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail).watchCaption().foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var icon: some View {
        switch state {
        case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(WatchTone.accent)
        case .inProgress: ProgressView()
        case .waiting: Image(systemName: "clock").foregroundStyle(.secondary)
        case .failed: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(WatchTone.attention)
        }
    }

    private var detail: String? {
        switch state {
        case .done: nil
        case .inProgress(let text), .waiting(let text), .failed(let text): text
        }
    }
}

/// Shared set-progress ring for the exercise list and active set entry.
struct WatchExerciseProgressRing: View {
    let presentation: WatchWorkoutExerciseRowPresentation

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.18), lineWidth: 3)
            if presentation.isPlanned {
                Circle().trim(from: 0, to: presentation.progress)
                    .stroke(WatchTone.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            Text("\(presentation.completedSetCount)")
                .watchCaptionSemiboldMonospaced()
                .lineLimit(1)
                .foregroundStyle(presentation.isPlanned ? WatchTone.accent : Color.secondary)
        }
        .frame(width: 32, height: 32)
        .accessibilityHidden(true)
    }
}

struct WatchPrimaryStartButton: View {
    var title: LocalizedStringKey = "Start"
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).frame(maxWidth: .infinity)
        }
        .buttonStyle(WatchPillStyle(kind: .primary))
        .accessibilityIdentifier("watchStrength.primaryStart")
    }
}
