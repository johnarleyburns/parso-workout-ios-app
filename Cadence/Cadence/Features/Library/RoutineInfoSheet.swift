import SwiftUI
import CadenceCore

struct RoutineInfoSheet: View {
    let info: RoutineInfo
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            CadenceAdaptivePage { _ in
                ScrollView {
                    VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                        Text(info.displaySummary)
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)

                        if let notes = info.notes?.trimmingCharacters(in: .whitespacesAndNewlines),
                           !notes.isEmpty {
                            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                                CadenceSectionHeader("Notes")
                                Text(notes)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .cadenceCard()
                        }

                        if let basis = info.evidenceBasis?.trimmingCharacters(in: .whitespacesAndNewlines),
                           !basis.isEmpty {
                            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                                CadenceSectionHeader("Evidence")
                                Text(basis)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .cadenceCard()
                        }

                        ForEach(info.citations) { citation in
                            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                                CadenceSectionHeader("The Science")
                                CitationLink(citation: citation,
                                             context: CitationRegistry.usageReasons[citation.id],
                                             identifier: "routineInfo.citation.\(citation.id)")
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .cadenceCard()
                        }
                    }
                    .frame(maxWidth: 680, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, CadenceTheme.pageTopInset)
                    .padding(.bottom, CadenceTheme.pageBottomInset)
                }
            }
            .navigationTitle(LocalizedStringKey(info.groupName))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() }
                }
            }
        }
        .accessibilityIdentifier("routineInfo")
        .cadenceSheetChrome()
    }
}
