import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The Progress tab's training-consistency heatmap (FR-5.4). All bucketing is
/// pure (`ConsistencyHeatmap`); this view only maps the semantic shade to a
/// color ramp. The redesign removes every streak surface (SPEC §4.11).
struct ConsistencyHeatmapView: View {
    let sessions: [WorkoutSession]
    var weeks: Int = 17
    var calendar: Calendar = .current
    var showsHeader = true

    private var display: ConsistencyHeatmapPresenter.Display {
        let now = Date()
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        let rawStart = calendar.date(byAdding: .day, value: -7 * weeks, to: end) ?? end
        let start = startOfWeek(for: rawStart)
        let dates = sessions.filter { $0.deletedAt == nil }.map(\.date)
        return ConsistencyHeatmapPresenter.display(
            sessionDates: dates,
            range: DateInterval(start: start, end: end),
            calendar: calendar)
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
    }

    var body: some View {
        let d = display
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            if showsHeader {
                Text("Consistency")
                    .cadenceFont(.bodySemibold)
                Text("\(d.trainedDays) days trained")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }

            let weekdaySymbols = calendar.veryShortStandaloneWeekdaySymbols ?? ["S", "M", "T", "W", "T", "F", "S"]
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(verbatim: symbol)
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                ForEach(d.cells) { cell in
                    cellView(cell)
                }
            }
            .accessibilityElement(children: .contain)

            if d.trainedDays == 0 {
                Text("Your training days fill in here.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                legend
            }
            Divider().padding(.top, 4)
            CitationLink(citation: CitationRegistry.frequencyMeta,
                         context: String(localized: "Why weekly training frequency matters"),
                         compact: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityIdentifier("progress.consistencyHeatmap")
    }

    @ViewBuilder
    private func cellView(_ cell: ConsistencyHeatmapPresenter.Cell) -> some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(color(for: cell.shade))
            .overlay { glyph(for: cell.shade, size: 16) }
            .aspectRatio(1, contentMode: .fit)
            .accessibilityLabel(cell.accessibilityLabel)
    }

    private var legend: some View {
        HStack(spacing: 6) {
            Text("Less").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            ForEach(ConsistencyHeatmapPresenter.Shade.allCases, id: \.rawValue) { shade in
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(color(for: shade))
                    .overlay { glyph(for: shade, size: 11) }
                    .frame(width: 12, height: 12)
            }
            Text("More").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func glyph(for shade: ConsistencyHeatmapPresenter.Shade, size: CGFloat) -> some View {
        let pips: Int = switch shade {
        case .none: 0
        case .light: 1
        case .medium: 2
        case .strong: 3
        case .peak: 4
        }
        if pips > 0 {
            let grid = Array(0..<pips)
            let dot = size * 0.2
            LazyVGrid(columns: [GridItem(.fixed(dot), spacing: 1),
                                GridItem(.fixed(dot), spacing: 1)], spacing: 1) {
                ForEach(grid, id: \.self) { _ in
                    Circle()
                        .fill(pips >= 3 ? Color.white : Color.primary)
                        .frame(width: dot, height: dot)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func color(for shade: ConsistencyHeatmapPresenter.Shade) -> Color {
        switch shade {
        case .none:   return CadenceTheme.elevated
        case .light:  return CadenceTheme.strength.opacity(0.24)
        case .medium: return CadenceTheme.strength.opacity(0.46)
        case .strong: return CadenceTheme.strength.opacity(0.72)
        case .peak:   return CadenceTheme.strength
        }
    }

    private func startOfWeek(for date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }
}
