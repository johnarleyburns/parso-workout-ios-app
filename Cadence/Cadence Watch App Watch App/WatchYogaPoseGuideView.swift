import SwiftUI
import CadenceCore
import CadenceFeatures

/// Cladiron Watch v4 screens 115–120 — an asana studied at your own pace, with
/// a full-photo view, numbered posture instructions, breath cues, modifications,
/// and (during a hold) a Resume action returning to the same pose and timer.
struct WatchYogaPoseGuideView: View {
    let pose: YogaPose
    var pausedRemaining: Int? = nil
    var onResume: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var showingPhoto = false

    private var text: YogaPoseText { pose.text(for: locale.identifier) }

    private var navigationTitleText: String {
        if let pausedRemaining {
            return String(localized: "Paused · \(formatTime(pausedRemaining))")
        }
        return text.name
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                hero
                ForEach(Array(numberedSections.enumerated()), id: \.offset) { index, section in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(String(format: "%02d", index + 1))
                                .monospacedDigit()
                            Text(LocalizedStringKey(section.title))
                        }
                        .watchBodyBold()
                        .foregroundStyle(WatchTone.yoga)
                        Text(section.body)
                            .watchBody()
                            .foregroundStyle(WatchTone.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("watch.yoga.guide.step.\(index)")
                }
                if let onResume {
                    Button {
                        WatchHaptics.tap()
                        onResume()
                        dismiss()
                    } label: {
                        Text("Resume")
                            .watchBodyBold()
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Capsule().fill(WatchTone.yoga))
                    }
                    .buttonStyle(.plain)
                    .handGestureShortcut(.primaryAction)
                    .accessibilityIdentifier("watch.yoga.guide.resume")
                }
                notes
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle(navigationTitleText)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showingPhoto) {
            enlargedPhoto
        }
        .accessibilityIdentifier("watch.yoga.guide")
    }

    private var hero: some View {
        VStack(spacing: 4) {
            Button {
                WatchHaptics.tap()
                showingPhoto = true
            } label: {
                WatchYogaMediaView(media: pose.media, contentMode: .fit, cornerRadius: 10)
                    .frame(maxWidth: .infinity, maxHeight: 128)
                    .frame(minHeight: 96)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Enlarge \(text.name) photo"))
            .accessibilityIdentifier("watch.yoga.guide.photo")
            .padding(.horizontal, 18)

            if !pose.sanskritName.isEmpty {
                Text(pose.sanskritName)
                    .watchBodyBold()
                    .foregroundStyle(WatchTone.yoga)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(verbatim: "\(categoryLabel) · \(String(localized: "Guide")) ›")
                .watchBodySemibold()
                .foregroundStyle(WatchTone.primary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var categoryLabel: String {
        switch pose.category.lowercased() {
        case "standing": return String(localized: "Standing")
        case "floor": return String(localized: "Floor")
        case "seated": return String(localized: "Seated")
        case "chair": return String(localized: "Chair")
        case "prone": return String(localized: "Prone")
        case "supine": return String(localized: "Supine")
        case "inversion": return String(localized: "Inversion")
        case "balance": return String(localized: "Balance")
        case "restorative": return String(localized: "Restorative")
        default: return pose.category.capitalized
        }
    }

    private var numberedSections: [(title: String, body: String)] {
        let raw = text.instructions.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return [] }
        var main = raw
        var exitText: String?
        if let range = raw.range(of: "To exit,", options: [.caseInsensitive]) {
            main = String(raw[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            exitText = String(raw[range.lowerBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let sentences = Self.sentences(in: main)
        var result: [(String, String)] = []
        let startTitle = firstSectionTitle(for: main)
        let middleTitles = [
            String(localized: "Align"), String(localized: "Refine"),
            String(localized: "Breathe"), String(localized: "Settle")
        ]
        for (index, sentence) in sentences.enumerated() {
            let title = index == 0
                ? startTitle
                : middleTitles[min(index - 1, middleTitles.count - 1)]
            result.append((title, sentence))
        }
        if let exitText {
            result.append((String(localized: "Exit"), exitText))
        } else if result.isEmpty {
            result.append((startTitle, raw))
        }
        return result
    }

    private func firstSectionTitle(for main: String) -> String {
        let lower = main.lowercased()
        if pose.category.lowercased() == "standing"
            || lower.hasPrefix("stand") || lower.hasPrefix("balance") {
            return String(localized: "Stand")
        }
        if lower.hasPrefix("from hands") || lower.hasPrefix("lie")
            || lower.hasPrefix("sit") || lower.hasPrefix("kneel") {
            return String(localized: "Enter")
        }
        return String(localized: "Start")
    }

    @ViewBuilder
    private var notes: some View {
        if !text.breathCue.isEmpty {
            WatchTitleSubtitleCard(title: "Breath", subtitle: text.breathCue)
                .accessibilityIdentifier("watch.yoga.guide.breath")
        }
        if !text.cues.isEmpty {
            WatchTitleSubtitleCard(title: "Cues", subtitle: text.cues.joined(separator: " · "))
                .accessibilityIdentifier("watch.yoga.guide.cues")
        }
        if !text.modifications.isEmpty {
            WatchTitleSubtitleCard(title: "Modify", subtitle: text.modifications.joined(separator: " · "))
                .accessibilityIdentifier("watch.yoga.guide.modifications")
        }
        if !text.avoidIf.isEmpty {
            WatchTitleSubtitleCard(title: "Avoid if",
                                   subtitle: text.avoidIf.joined(separator: " · "))
                .accessibilityIdentifier("watch.yoga.guide.avoid")
        }
        if let attribution = pose.media?.attribution, !attribution.isEmpty {
            Text(attribution)
                .watchCaption()
                .foregroundStyle(WatchTone.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("watch.yoga.guide.attribution")
        }
    }

    private var enlargedPhoto: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 8) {
                HStack {
                    Spacer()
                    Button("Done") { showingPhoto = false }
                        .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                        .frame(width: 64)
                }
                WatchYogaMediaView(media: pose.media, contentMode: .fit, cornerRadius: 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
    }

    private func formatTime(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private static func sentences(in text: String) -> [String] {
        var result: [String] = []
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex,
                                 options: [.bySentences, .substringNotRequired]) { _, range, _, _ in
            let sentence = text[range].trimmingCharacters(in: .whitespacesAndNewlines)
            if !sentence.isEmpty { result.append(sentence) }
        }
        return result
    }
}
