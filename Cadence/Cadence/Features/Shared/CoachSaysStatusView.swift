import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Local-only diagnostic surface for Coach says. It reports whether Apple's
/// on-device model is available and what the last request did, without logging
/// workout content, identifiers, or prompts.
struct CoachSaysStatusView: View {
    @MainActor private var diagnostics: CoachSaysDiagnostics { CoachSaysDiagnostics.shared }

    var body: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                        Image(systemName: "sparkles")
                            .cadenceFont(.title)
                            .foregroundStyle(CadenceTheme.accentText)
                            .accessibilityHidden(true)
                        Text("Coach says status")
                            .cadenceFont(.title)
                            .foregroundStyle(CadenceTheme.textPrimary)
                    }
                    .cadenceCard()

                    VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                        CadenceSectionHeader("On-device model")
                        Text(verbatim: diagnostics.availability)
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("coachSays.status.availability")
                    }
                    .cadenceCard()

                    VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                        CadenceSectionHeader("Last request")
                        Text(verbatim: diagnostics.last)
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("coachSays.status.last")
                    }
                    .cadenceCard()

                    Text("Coach says runs only on Apple's on-device Foundation Models. Workout facts stay on this iPhone; nothing is sent to a developer server.")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: 680, alignment: .leading)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
        }
        .navigationTitle("Coach says status")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { diagnostics.refreshAvailability() }
        .accessibilityIdentifier("coachSays.status")
    }
}
