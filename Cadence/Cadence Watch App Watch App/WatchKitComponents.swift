import SwiftUI
import WatchKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

// Watch redesign (plans/watch-redesign/2026-09-30/DESIGN.md §3): the Cladiron watch kit — the same
// component vocabulary as the Platterhead/Voxglass Watch Listening Kit, tuned for training.

enum WatchTone {
    /// Existing Cladiron accent for active selection.
    static let accent = Color(red: 0x3D / 255, green: 0xDC / 255, blue: 0x83 / 255)
    static let accentInk = Color.black
    static let accentSoft = Color(red: 0x0F / 255, green: 0x2E / 255, blue: 0x1D / 255)
    /// Filled confirmation action: green fill with black glyph.
    static let confirmation = Color(red: 0x30 / 255, green: 0xD1 / 255, blue: 0x58 / 255)
    /// `CadenceTheme.achievement` — PRs only.
    static let gold = Color(red: 0.95, green: 0.66, blue: 0.23)
    static let heart = Color(red: 0xFF / 255, green: 0x4F / 255, blue: 0x5E / 255)
    static let attention = Color.orange
    /// Black canvas; custom buttons use #252529.
    static let canvas = Color.black
    static let buttonBackground = Color(red: 0x25 / 255, green: 0x25 / 255, blue: 0x29 / 255)
    static let surface = buttonBackground
    static let surfaceRaised = Color(red: 0x2F / 255, green: 0x2F / 255, blue: 0x34 / 255)
    static let primary = Color.white
    static let secondary = Color(red: 0xBE / 255, green: 0xBE / 255, blue: 0xC4 / 255)
    /// Phase accents are icons/rules only (warm-up, cool-down, yoga).
    static let warmUp = Color(red: 0xFF / 255, green: 0x9F / 255, blue: 0x0A / 255)
    static let coolDown = Color(red: 0x64 / 255, green: 0xD2 / 255, blue: 0xFF / 255)
    static let yoga = Color(red: 0xBF / 255, green: 0x5A / 255, blue: 0xF2 / 255)
    static let accentBright = accent
    static let accentGradient = LinearGradient(colors: [accent, accent], startPoint: .top, endPoint: .bottom)
    /// Cool secondary treatment for cardio actions (never PR gold / attention orange).
    static let cardio = Color(red: 0x3F / 255, green: 0xB7 / 255, blue: 0xE0 / 255)
    static let cardioDeep = Color(red: 0x0B / 255, green: 0x3A / 255, blue: 0x4D / 255)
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

    private var metricValue: some View {
        Text(value)
            .font(WatchType.title)
            .monospacedDigit()
            .lineLimit(1)
            .layoutPriority(2)
    }

    private var metricUnit: some View {
        Text(unit)
            .font(WatchType.captionSemibold)
            .foregroundStyle(WatchTone.secondary)
            .lineLimit(1)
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
            .padding(.top, 1)
            .padding(.bottom, 0)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isFocused ? WatchTone.accentSoft : WatchTone.buttonBackground))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isFocused ? WatchTone.accent : Color.clear, lineWidth: 2))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(Text("\(value) \(unit)"))
        .accessibilityHint(hint)
        .accessibilityAddTraits(isFocused ? .isSelected : [])
    }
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

/// Shared explicit back affordance for pages presented as a stage inside the
/// workout pager. Those screens sit under a hidden navigation back button, so
/// they must provide their own way out instead of trapping the user.
struct WatchBackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(WatchType.bodySemibold)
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
                .font(WatchType.caption)
                .foregroundStyle(WatchTone.accent)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if !citations.isEmpty {
                Button { showingCitation = true } label: {
                    Label("The science", systemImage: "info.circle").font(WatchType.captionSemibold)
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
            Text(claim).font(WatchType.body).listRowBackground(Color.clear)
            ForEach(citations) { citation in
                VStack(alignment: .leading, spacing: 3) {
                    Text(citation.title)
                        .font(WatchType.captionSemibold)
                        .foregroundStyle(WatchTone.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: citation.authors)
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: "\(citation.year) · \(citation.source)")
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let url = URL(string: citation.url) {
                        Link(destination: url) {
                            Label("Open source", systemImage: "safari")
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .font(WatchType.caption)
                .padding(.vertical, 2)
                .userActivity("guru.parso.cladiron.citation") { activity in
                    activity.isEligibleForHandoff = true
                    activity.webpageURL = URL(string: citation.url)
                }
                .accessibilityElement(children: .contain)
            }
            Text("Open on iPhone from the App Switcher to read the paper.")
                .font(WatchType.caption).foregroundStyle(.secondary)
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
                Text(title).font(WatchType.bodySemibold)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail).font(WatchType.caption).foregroundStyle(.secondary)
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
                .font(WatchType.captionSemibold.monospacedDigit())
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
            Label(title, systemImage: "play.fill").frame(maxWidth: .infinity)
        }
        .buttonStyle(WatchPillStyle(kind: .primary))
        .accessibilityIdentifier("watchStrength.primaryStart")
    }
}
