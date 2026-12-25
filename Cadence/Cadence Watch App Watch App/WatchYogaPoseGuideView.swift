import SwiftUI
import Foundation
import CadenceCore
import CadenceFeatures

/// Cladiron Watch v4 screens 115–120 — an asana studied at your own pace, with
/// a full-photo view, numbered posture instructions, breath cues, modifications,
/// and (during a hold) a Resume action returning to the same pose and timer.
struct WatchYogaPoseGuideView: View {
    let pose: YogaPose
    var pausedRemaining: Int? = nil
    var onResume: (() -> Void)? = nil
    var onBack: (() -> Void)? = nil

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
        guideContent
            .watchScreenTitle(verbatim: navigationTitleText, showsBack: false)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showingPhoto) {
            enlargedPhoto
        }
        .accessibilityIdentifier("watch.yoga.guide")
    }

    private var guideContent: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    hero
                    WatchYogaPoseTextSections(pose: pose, onResume: resumeAction)
                    WatchBackButton {
                        if let onBack {
                            WatchHaptics.tap()
                            onBack()
                        } else {
                            dismiss()
                        }
                    }
                    .accessibilityIdentifier("watch.yoga.guide.back")
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(WatchTone.canvas.ignoresSafeArea())
            .onAppear {
                guard pausedRemaining != nil,
                      let last = WatchYogaPoseTextPresentation.numberedSections(
                        for: pose, localeIdentifier: locale.identifier).indices.last else { return }
                DispatchQueue.main.async {
                    proxy.scrollTo("step-\(last)", anchor: .top)
                }
            }
        }
    }

    private var resumeAction: (() -> Void)? {
        guard let onResume else { return nil }
        return {
            WatchHaptics.tap()
            onResume()
            dismiss()
        }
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
            .buttonStyle(.watchTap)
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

}

/// Shared pose instruction/notes content used by the full pose guide and the
/// active yoga face (where it sits beneath the timer as scrollable detail).
struct WatchYogaPoseTextSections: View {
    let pose: YogaPose
    var onResume: (() -> Void)? = nil
    @Environment(\.locale) private var locale

    private var text: YogaPoseText { pose.text(for: locale.identifier) }

    private var sections: [(title: String, body: String)] {
        WatchYogaPoseTextPresentation.numberedSections(
            for: pose, localeIdentifier: locale.identifier)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(sections.enumerated()), id: \.offset) { index, section in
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
                .id("step-\(index)")
            }
            if let onResume {
                Button {
                    onResume()
                } label: {
                    Text("Resume")
                        .watchBodyBold()
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(WatchTone.yoga))
                }
                .buttonStyle(.watchTap)
                .handGestureShortcut(.primaryAction)
                .accessibilityIdentifier("watch.yoga.guide.resume")
                .id("resume")
            }
            notes
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var notes: some View {
        if !text.breathCue.isEmpty {
            WatchTitleSubtitleCard(title: String(localized: "Breath"), subtitle: text.breathCue)
                .accessibilityIdentifier("watch.yoga.guide.breath")
        }
        if !text.cues.isEmpty {
            WatchTitleSubtitleCard(title: String(localized: "Cues"), subtitle: text.cues.joined(separator: " · "))
                .accessibilityIdentifier("watch.yoga.guide.cues")
        }
        if !text.modifications.isEmpty {
            WatchTitleSubtitleCard(title: String(localized: "Modify"), subtitle: text.modifications.joined(separator: " · "))
                .accessibilityIdentifier("watch.yoga.guide.modifications")
        }
        if !text.avoidIf.isEmpty {
            WatchTitleSubtitleCard(title: String(localized: "Avoid if"),
                                   subtitle: text.avoidIf.joined(separator: " · "))
                .accessibilityIdentifier("watch.yoga.guide.avoid")
        }
    }
}

enum WatchYogaPoseTextPresentation {
    static func numberedSections(for pose: YogaPose,
                                 localeIdentifier: String) -> [(title: String, body: String)] {
        let raw = pose.text(for: localeIdentifier).instructions
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return [] }
        var main = raw
        var exitText: String?
        if let range = raw.range(of: "To exit,", options: [.caseInsensitive]) {
            main = String(raw[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            exitText = String(raw[range.lowerBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        var result: [(title: String, body: String)] = [(firstSectionTitle(for: pose, main: main), main)]
        if let exitText {
            result.append((String(localized: "Exit"), exitText))
        }
        return result
    }

    private static func firstSectionTitle(for pose: YogaPose, main: String) -> String {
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
}
