import SwiftUI
import CadenceCore

/// Explains RPE (Rate of Perceived Exertion) and the RIR-based scale
/// so the user knows how to estimate it on every set.
struct RPEInfoView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Rate of Perceived Exertion — how hard a set felt, from 1 (very light) to 10 (maximal effort).")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }

                Section("How to estimate") {
                    ForEach(rpeScale, id: \.rpe) { row in
                        HStack(spacing: 12) {
                            Text("RPE \(row.rpe)")
                                .cadenceFont(.bodySemiboldMonospaced)
                                .frame(minWidth: 48, alignment: .leading)
                                .foregroundStyle(rpeColor(row.rpe))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(row.label).cadenceFont(.body)
                                Text(row.detail).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                Section {
                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        Text("RIR").cadenceFont(.bodyMedium)
                        Text("Reps in Reserve — how many more reps you could have done")
                            .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("RIR = 10 − RPE (e.g., RPE 8 ≈ 2 RIR). Most working sets fall between RPE 7–9 (1–3 RIR).")
                        .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Section {
                    CitationLink(citation: CitationRegistry.rpeAutoregulation)
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("What is RPE?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() }
                }
            }
        }
    }

    private struct RPERow {
        let rpe: Int
        let label: String
        let detail: String
    }

    private let rpeScale: [RPERow] = [
        .init(rpe: 10, label: String(localized: "Maximal"), detail: String(localized: "Couldn't do another rep (0 RIR)")),
        .init(rpe: 9, label: String(localized: "Very hard"), detail: String(localized: "Could do 1 more rep (1 RIR)")),
        .init(rpe: 8, label: String(localized: "Hard"), detail: String(localized: "Could do 2 more reps (2 RIR)")),
        .init(rpe: 7, label: String(localized: "Moderately hard"), detail: String(localized: "Could do 3 more reps (3 RIR)")),
        .init(rpe: 6, label: String(localized: "Moderate"), detail: String(localized: "Could do 4+ more reps")),
        .init(rpe: 5, label: String(localized: "Light"), detail: String(localized: "Warm-up feel, easy")),
        .init(rpe: 4, label: String(localized: "Very light"), detail: String(localized: "Barely any effort")),
        .init(rpe: 3, label: String(localized: "Minimal"), detail: String(localized: "Movement practice")),
        .init(rpe: 2, label: String(localized: "Trivial"), detail: String(localized: "No effort at all")),
        .init(rpe: 1, label: String(localized: "Rest"), detail: String(localized: "No exertion")),
    ]

    private func rpeColor(_ rpe: Int) -> Color {
        switch rpe {
        case 9...10: return CadenceTheme.destructive
        case 7...8:  return CadenceTheme.warning
        case 5...6:  return CadenceTheme.accentText
        default:     return CadenceTheme.textSecondary
        }
    }
}
