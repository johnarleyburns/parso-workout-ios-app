import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Dismissible live Routine details sheet opened from the active workout's
/// top-right overflow menu. Shows every exercise, what has been logged, and
/// what remains.
struct StrengthLiveRoutineDetailsSheet: View {
    let title: String
    let rows: [LiveRoutineDetailsRow]
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
                    if rows.isEmpty {
                        ContentUnavailableView("No exercises yet",
                                               systemImage: "list.bullet",
                                               description: Text("Add an exercise to build your routine."))
                    } else {
                        ForEach(rows) { row in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text(verbatim: row.name)
                                        .cadenceFont(.bodySemibold)
                                        .foregroundStyle(CadenceTheme.textPrimary)
                                    Spacer(minLength: 8)
                                    Text(verbatim: row.statusText)
                                        .cadenceFont(.captionSemibold)
                                        .foregroundStyle(CadenceTheme.accentText)
                                }
                                Text(verbatim: row.doneText)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(verbatim: row.remainingText)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(CadenceTheme.cardInset)
                            .background(CadenceTheme.card,
                                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                             style: .continuous))
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("strength.routineDetails.row.\(row.id.uuidString)")
                        }
                    }
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.vertical, CadenceTheme.pageTopInset)
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { onClose() }
                        .accessibilityIdentifier("strength.routineDetails.done")
                }
            }
        }
        .accessibilityIdentifier("strength.routineDetails.sheet")
    }
}
