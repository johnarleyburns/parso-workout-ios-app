import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Muscle-group volume vs plan section (§1). Rendered as a standalone
/// SwiftUI view to keep `YourWeekView` under the ratchet ceiling.
struct CoachPartVolumeSection: View {
    let trainingFacts: TrainingFacts
    let optimizedPlan: OptimizedCoachPlan
    @State private var volumeWarningMessage: String?

    var body: some View {
        Section {
            VStack(spacing: 8) {
                summaryHeader
                Divider()
                ForEach(volumeRows) { row in
                    partVolumeRow(row)
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Muscle-group volume vs plan")
        } footer: {
            if let citation = CitationRegistry.citation(forId: "volumeDoseResponse") {
                CitationLink(citation: citation, compact: true)
            }
        }
        .alert("Volume warning", isPresented: Binding(
            get: { volumeWarningMessage != nil },
            set: { if !$0 { volumeWarningMessage = nil } })) {
                Button("OK", role: .cancel) { volumeWarningMessage = nil }
            } message: {
                Text(volumeWarningMessage ?? "")
            }
        .accessibilityIdentifier("yourPlan.partVolume")
    }

    // MARK: - Computed

    private var volumeRows: [WeekVolumePresenter.PartRow] {
        WeekVolumePresenter.rows(facts: trainingFacts, optimized: optimizedPlan)
    }

    private var volumeSummary: WeekVolumePresenter.Summary {
        WeekVolumePresenter.summary(rows: volumeRows)
    }

    // MARK: - Aggregate header

    private var summaryHeader: some View {
        Group {
            HStack {
                Text("Sets this week").cadenceFont(.bodySemibold)
                Spacer()
                Text("\(Format.sets(volumeSummary.doneSets)) sets")
                    .cadenceFont(.bodySemibold).monospacedDigit()
            }
            HStack(spacing: 0) {
                Text("of ~\(Int(volumeSummary.recommendedSets.rounded())) recommended")
                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                Spacer()
            }
            let maxScale = max(1, volumeRows.map { max($0.barFractionDone + $0.barFractionPlanned, $0.mevTickFraction) }.max() ?? 1)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3).fill(CadenceTheme.raisedSurface).frame(height: 8)
                    let totalDoneFrac = min(1, maxScale > 0 ? volumeSummary.doneSets / (volumeSummary.recommendedSets * 1.2) : 0)
                    RoundedRectangle(cornerRadius: 3).fill(CadenceTheme.success)
                        .frame(width: max(0, geo.size.width * totalDoneFrac), height: 8)
                }
            }
            .frame(height: 8)
        }
    }

    // MARK: - Per-part row

    private func partVolumeRow(_ row: WeekVolumePresenter.PartRow) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(row.displayName).cadenceFont(.body)
                    .accessibilityHidden(true)
                Spacer()
                HStack(spacing: 4) {
                    Text("\(Format.sets(row.doneSets)) sets")
                        .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                    if warningMessage(for: row) != nil {
                        Button {
                            volumeWarningMessage = warningMessage(for: row)
                        } label: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .cadenceFont(.captionSemibold)
                                .foregroundStyle(CadenceTheme.warning)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Volume warning for \(row.displayName)")
                    }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("yourPlan.partVolume.\(row.group.rawValue)")
            .accessibilityLabel(accessibilityLabel(for: row))

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(CadenceTheme.raisedSurface)
                        .frame(height: 6)

                    if row.barFractionDone > 0 {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(barColor(for: row.status))
                            .frame(width: max(0, geo.size.width * min(1, row.barFractionDone)), height: 6)
                    }

                    if row.barFractionPlanned > 0 {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(barColor(for: row.status).opacity(0.5))
                            .frame(width: max(0, geo.size.width * min(1, row.barFractionPlanned)), height: 6)
                            .offset(x: max(0, geo.size.width * row.barFractionDone))
                            .overlay(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(CadenceTheme.separator.opacity(0.6))
                                    .frame(width: max(0, geo.size.width * min(1, row.barFractionPlanned)), height: 6)
                                    .offset(x: max(0, geo.size.width * row.barFractionDone))
                                    .mask(hatchPattern)
                            }
                    }

                    if row.mevTickFraction > 0 {
                        Rectangle()
                            .fill(CadenceTheme.separator)
                            .frame(width: 2, height: 10)
                            .offset(x: max(0, geo.size.width * row.mevTickFraction - 1))
                    }
                }
            }
            .frame(height: 10)
        }
    }

    // MARK: - Helpers

    private func warningMessage(for row: WeekVolumePresenter.PartRow) -> String? {
        switch row.status {
        case .short(let toGo):
            return String(localized: "\(row.displayName) is \(Format.sets(toGo)) sets below the current minimum. You can add work if that fits your recovery and plan.")
        case .high:
            return "\(row.displayName) is above the current recommended range. Consider reducing volume or allowing more recovery before adding more work."
        case .targetMet, .onTrack:
            return nil
        }
    }

    private func barColor(for status: WeekVolumePresenter.PartRow.Status) -> Color {
        switch status {
        case .targetMet, .onTrack: return CadenceTheme.success
        case .short: return CadenceTheme.warning
        case .high: return CadenceTheme.textSecondary
        }
    }

    private var hatchPattern: some View {
        Canvas { context, size in
            let stride: CGFloat = 4
            var x: CGFloat = 0
            while x < size.width {
                var path = Path()
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x - size.height, y: size.height))
                path.addLine(to: CGPoint(x: x - size.height + 2, y: size.height))
                path.addLine(to: CGPoint(x: x + 2, y: 0))
                path.closeSubpath()
                context.fill(path, with: .color(CadenceTheme.separator.opacity(0.5)))
                x += stride
            }
        }
    }

    private func accessibilityLabel(for row: WeekVolumePresenter.PartRow) -> String {
        let statusText: String
        switch row.status {
        case .targetMet: statusText = "target met"
        case .onTrack: statusText = "within target range"
        case .short(let toGo): statusText = String(localized: "\(Int(toGo.rounded())) sets to go")
        case .high: statusText = "above maximum recommended"
        }
        return String(localized: "\(row.displayName): \(Format.sets(row.doneSets)) sets done, \(Format.sets(row.plannedSets)) planned, \(statusText). Recommended \(Int(row.band.lowerBound.rounded())) to \(Int(row.band.upperBound.rounded())).")
    }
}
