import SwiftUI
import Charts
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// One bar for each week, month or year, with the latest spelled out.
struct DistanceTotalsChart: View {
    let totals: [DistanceTotal]
    let type: CardioType
    let period: DistanceTotals.Period
    let unit: DistanceUnitPreference

    private var component: Calendar.Component { period == .week ? .weekOfYear : period == .month ? .month : .year }

    var body: some View {
        if let latest = totals.last {
            VStack(alignment: .leading, spacing: 4) {
                heading.cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                Text(verbatim: amount(latest.meters)).cadenceFont(.title).monospacedDigit()
                Text("\(latest.count) workouts · \(Format.duration(latest.movingSeconds)) moving")
                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("endurance.total")
            Chart(totals) { total in
                BarMark(x: .value("Start", total.start, unit: component),
                        y: .value("Distance", total.meters / DistanceFormat.unitMeters(unit)))
                    .foregroundStyle(total.id == latest.id ? CadenceTheme.pace : CadenceTheme.pace.opacity(0.5))
                    .cornerRadius(3)
                    .accessibilityLabel(Text(total.start, format: .dateTime.year().month().day()))
                    .accessibilityValue(Text(verbatim: amount(total.meters)))
            }
            .chartYAxisLabel { Text(verbatim: unit.abbreviation) }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: period == .year ? 5 : 4)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: period == .year ? .dateTime.year()
                        : period == .month ? .dateTime.month(.abbreviated) : .dateTime.month(.abbreviated).day())
                }
            }
            .frame(height: 170)
            .padding(.vertical, 6)
        }
    }

    private var heading: Text {
        switch period {
        case .week: return Text("This week")
        case .month: return Text("This month")
        case .year: return Text("This year")
        }
    }

    private func amount(_ meters: Double) -> String {
        type == .swim ? DistanceFormat.swimDistance(meters, yards: unit == .miles) : DistanceFormat.total(meters, unit: unit)
    }
}
