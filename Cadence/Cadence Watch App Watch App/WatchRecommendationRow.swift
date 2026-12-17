import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// One tappable Today recommendation (strength or cardio) on the watch launcher.
struct WatchRecommendationRow: View {
    let row: WatchTodayRecommendations.Row
    let onStart: () -> Void

    var body: some View {
        let isStrength = row.modality == .strength
        let session = row.session
        let detail: String
        if isStrength {
            detail = session.exerciseNames.prefix(3).joined(separator: " · ")
        } else {
            detail = [session.durationMinutes.map { "\($0) min" }, session.zone.map { "Z\($0)" }]
                .compactMap { $0 }.joined(separator: " · ")
        }
        let title = session.label.isEmpty ? (isStrength ? "Strength" : "Cardio") : session.label
        return Button(action: onStart) {
            VStack(alignment: .leading, spacing: 2) {
                if row.isAlsoPlanned {
                    Text("Also planned today").font(WatchType.captionBold).foregroundStyle(WatchTone.gold)
                } else {
                    Text(session.isUserScheduled
                         ? LocalizedStringKey("Scheduled")
                         : LocalizedStringKey("Today"))
                        .font(WatchType.captionBold).foregroundStyle(isStrength ? WatchTone.accent : WatchTone.cardio)
                }
                Label(title, systemImage: isStrength ? "dumbbell.fill" : "figure.run")
                    .font(WatchType.bodySemibold)
                    .foregroundStyle(isStrength ? WatchTone.accent : WatchTone.cardio)
                    .fixedSize(horizontal: false, vertical: true)
                if !detail.isEmpty {
                    Text(detail).font(WatchType.caption).foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let note = session.adviceNote {
                    Text(note).font(WatchType.caption).foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Start \(title)"))
        .accessibilityValue(session.isUserScheduled ? Text("Scheduled") : Text(verbatim: ""))
        .accessibilityIdentifier(row.accessibilityIdentifier)
    }
}
