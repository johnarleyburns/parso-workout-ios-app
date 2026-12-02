import SwiftUI
import WatchKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

// Watch redesign (plans/watch-redesign/2026-09-30/DESIGN.md §3): the Cladiron watch kit — the same
// component vocabulary as the Platterhead/Voxglass Watch Listening Kit, tuned for training.

enum WatchTone {
    /// Cladiron AccentColor (dark) `#3DDC83`.
    static let accent = Color(red: 0x3D / 255, green: 0xDC / 255, blue: 0x83 / 255)
    static let accentInk = Color(red: 0x04 / 255, green: 0x14 / 255, blue: 0x0B / 255)
    static let accentSoft = Color(red: 0x0F / 255, green: 0x2E / 255, blue: 0x1D / 255)
    /// `CadenceTheme.achievement` — PRs only.
    static let gold = Color(red: 0.95, green: 0.66, blue: 0.23)
    static let heart = Color(red: 0xFF / 255, green: 0x4F / 255, blue: 0x5E / 255)
    static let attention = Color.orange
    static let surface = Color(red: 0x1C / 255, green: 0x1F / 255, blue: 0x24 / 255)
    static let surfaceRaised = Color(red: 0x2A / 255, green: 0x2E / 255, blue: 0x35 / 255)
    /// Brighter accent stop so rings and primary pills read as lit, not flat.
    static let accentBright = Color(red: 0x9B / 255, green: 0xF5 / 255, blue: 0xC4 / 255)
    static let accentGradient = LinearGradient(colors: [accentBright, accent], startPoint: .top, endPoint: .bottom)
    /// Cool secondary treatment for cardio actions (never PR gold / attention orange).
    static let cardio = Color(red: 0x3F / 255, green: 0xB7 / 255, blue: 0xE0 / 255)
    static let cardioDeep = Color(red: 0x0B / 255, green: 0x3A / 255, blue: 0x4D / 255)
    /// Dark green-to-teal card surface for the ready state.
    static let readyGradient = LinearGradient(
        colors: [Color(red: 0.08, green: 0.35, blue: 0.2), Color(red: 0.04, green: 0.22, blue: 0.24), Color(red: 0.02, green: 0.08, blue: 0.08)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    /// Calm dark teal/green surface for the rest day.
    static let restGradient = LinearGradient(
        colors: [Color(red: 0.06, green: 0.2, blue: 0.2), Color(red: 0.03, green: 0.1, blue: 0.1)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let ringGradient = AngularGradient(colors: [accent.opacity(0.55), accent, accentBright], center: .center)
}

/// The wall clock shown in the top-right of every workout page. A single
/// component keeps the type and refresh cadence identical while paging.
struct WatchToolbarClock: View {
    var identifier: String = "watch.clock"

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            Text(context.date, format: .dateTime.hour().minute())
                .font(.caption2.weight(.semibold).monospacedDigit())
                .accessibilityIdentifier(identifier)
        }
    }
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

    private var metricValue: some View {
        Text(value)
            .font(.system(.title3, design: .rounded).weight(.bold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(WatchSetCardMetricLayout.valueMinimumScaleFactor)
            .allowsTightening(true)
            .layoutPriority(2)
    }

    private var metricUnit: some View {
        Text(unit)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(WatchSetCardMetricLayout.unitMinimumScaleFactor)
            .fixedSize(horizontal: true, vertical: false)
            .layoutPriority(1)
    }

    var body: some View {
        Button { onFocus() } label: {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 2) { metricValue; metricUnit }
                VStack(alignment: .center, spacing: 0) { metricValue; metricUnit }
            }
            .padding(.horizontal, 6)
            .padding(.top, 6)
            .padding(.bottom, 2)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isFocused ? WatchTone.accentSoft : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isFocused ? WatchTone.accent : Color.clear, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(Text("\(value) \(unit)"))
        .accessibilityHint(hint)
    }
}

/// §3 `ActionPill`: a 46 pt (primary) or 34 pt (small) capsule button.
struct WatchPillStyle: ButtonStyle {
    enum Kind { case primary, secondary, destructive, light }
    var kind: Kind = .primary
    var small = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font((small ? Font.footnote : Font.headline).weight(.bold))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: small ? 34 : 46)
            .padding(.horizontal, 6)
            .background(Capsule().fill(fill))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }

    private var foreground: Color {
        switch kind {
        case .primary: WatchTone.accentInk
        case .secondary: .primary
        case .destructive: .red
        case .light: .black
        }
    }

    private var fill: AnyShapeStyle {
        kind == .primary ? AnyShapeStyle(WatchTone.accentGradient) : AnyShapeStyle(background)
    }

    private var background: Color {
        switch kind {
        case .primary: WatchTone.accent
        case .secondary: WatchTone.surfaceRaised
        case .destructive: Color.red.opacity(0.18)
        case .light: .white
        }
    }
}

/// Shared explicit back affordance for pages presented as a stage inside the
/// workout pager. Those screens sit under a hidden navigation back button, so
/// they must provide their own way out instead of trapping the user.
struct WatchBackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.body.weight(.semibold))
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Back"))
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
                .font(.caption2)
                .foregroundStyle(WatchTone.accent)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if !citations.isEmpty {
                Button { showingCitation = true } label: {
                    Label("The science", systemImage: "info.circle").font(.caption2.weight(.semibold))
                }
                .buttonStyle(.plain)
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

    var body: some View {
        List {
            Text(claim).font(.footnote).listRowBackground(Color.clear)
            ForEach(citations) { citation in
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: "\(citation.authors) · \(citation.year)").font(.caption2.weight(.semibold))
                    Text(citation.title).font(.caption2).foregroundStyle(.secondary)
                    Text(citation.source).font(.caption2).foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
                .userActivity("guru.parso.cladiron.citation") { activity in
                    activity.isEligibleForHandoff = true
                    activity.webpageURL = URL(string: citation.url)
                }
                .accessibilityElement(children: .combine)
            }
            Text("Open on iPhone from the App Switcher to read the paper.")
                .font(.caption2).foregroundStyle(.secondary)
                .listRowBackground(Color.clear)
        }
        .navigationTitle("The science")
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
                Text(title).font(.footnote.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail).font(.caption2).foregroundStyle(.secondary)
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
                .font(.caption.monospacedDigit().weight(.semibold))
                .lineLimit(1)
                .foregroundStyle(presentation.isPlanned ? WatchTone.accent : Color.secondary)
        }
        .frame(width: 32, height: 32)
        .accessibilityHidden(true)
    }
}
