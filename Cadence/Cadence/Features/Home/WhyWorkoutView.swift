import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Why this workout (SPEC §4.3): the existing rationale as up to three plain
/// lines, the existing Coach says setting, the existing Sources list, and one
/// primary Start action. Pushed from Today's hero Why? link.
struct WhyWorkoutView: View {
    let presentation: HomeCoachPresentation
    let rationale: SuggestedWorkoutRationale?
    let workoutTitle: String?
    let onStart: () -> Void

    @Environment(AppSettings.self) private var settingsObject
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var settings = settingsObject
        let why = RedesignWhyPresenter.make(
            presentation: presentation,
            rationale: rationale,
            workoutTitle: workoutTitle)
        let citations = CitationPresenter.citations(forIds: why.citationIDs)
        ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                if let title = why.title, !title.isEmpty {
                    Text(verbatim: title)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("why.workoutTitle")
                }
                if !why.lines.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(why.lines.enumerated()), id: \.offset) { index, line in
                            if index > 0 { Divider() }
                            Text(verbatim: line)
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, CadenceTheme.cardInset)
                                .padding(.vertical, 14)
                                .accessibilityIdentifier("why.line.\(index)")
                        }
                    }
                    .background(CadenceTheme.card,
                                in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                     style: .continuous))
                    .accessibilityIdentifier("why.lines")
                }
                VStack(alignment: .leading, spacing: 0) {
                    Toggle("Coach says", isOn: $settings.coachSaysEnabled)
                        .cadenceFont(.bodyMedium)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .tint(CadenceTheme.strength)
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                        .padding(.horizontal, CadenceTheme.cardInset)
                        .accessibilityIdentifier("why.coachSays")
                    Divider()
                    NavigationLink {
                        CoachSourcesView(citations: citations)
                    } label: {
                        HStack(spacing: CadenceTheme.rowGap) {
                            Text("Sources")
                                .cadenceFont(.bodyMedium)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .cadenceFont(.captionSemibold)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, CadenceTheme.cardInset)
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("why.sources")
                }
                .background(CadenceTheme.card,
                            in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                 style: .continuous))
                Button {
                    Haptics.selection()
                    onStart()
                } label: {
                    Text(verbatim: why.actionTitle)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle(
                    tint: CadenceTheme.strength,
                    minHeight: Double(CadenceTheme.primaryButtonHeight),
                    labelFont: CadenceType.primaryAction))
                .accessibilityIdentifier("why.start")
                .accessibilityLabel(Text(verbatim: why.actionTitle))
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .padding(.bottom, CadenceTheme.pageBottomInset)
        }
        .background(CadenceTheme.background.ignoresSafeArea())
        .navigationTitle("Why this workout")
        .navigationBarTitleDisplayMode(.large)
        .navigationBarBackButtonHidden(true)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                CadenceCircleButton(systemImage: "chevron.left",
                                    label: "Back",
                                    accessibilityIdentifier: "why.back") {
                    dismiss()
                }
            }
        }
        .accessibilityIdentifier("why.screen")
    }
}
