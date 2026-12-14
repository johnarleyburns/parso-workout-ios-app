import SwiftUI
import CadenceCore

struct RoutineInfoSheet: View {
    let info: RoutineInfo
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(info.displaySummary)
                        .font(CadenceType.body)
                        .fixedSize(horizontal: false, vertical: true)

                    ForEach(info.citations) { citation in
                        VStack(alignment: .leading, spacing: 8) {
                            Text("The Science").font(CadenceType.bodySemibold)
                            CitationLink(citation: citation,
                                         context: CitationRegistry.usageReasons[citation.id],
                                         identifier: "routineInfo.citation.\(citation.id)")
                        }
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding()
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
    }
}
