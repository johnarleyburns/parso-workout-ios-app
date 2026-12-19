import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Unified Today coaching card: one true observation, optional current weather,
/// and a single compatible action. Duplicate Today banners are suppressed by
/// rendering the presentation through this one card.
struct HomeCoachSaysCard: View {
    let presentation: HomeCoachPresentation
    let onPrimary: () -> Void
    let onAlternate: () -> Void
    let onViewThisWeek: () -> Void
    let onOpenSourceWorkout: (UUID) -> Void
    @State private var showingWhy = false

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            header
            if presentation.intent == .loading {
                loadingBody
            } else {
                bodyContent
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CadenceTheme.cardInset)
        .background(CadenceTheme.accentSoft,
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.coachSays")
        .sheet(isPresented: $showingWhy) {
            CoachSaysDetailSheet(text: presentation.message,
                                 details: presentation.whyDetails)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            Image(systemName: "sparkles")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.accentText)
                .accessibilityHidden(true)
            Text("Coach Says")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.accentText)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if presentation.intent != .loading {
                Button {
                    Haptics.selection()
                    showingWhy = true
                } label: {
                    HStack(spacing: 2) {
                        Text("Why?")
                        Image(systemName: "chevron.right")
                            .cadenceFont(.caption)
                            .accessibilityHidden(true)
                    }
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.coachSays.why")
                .accessibilityHint("Shows the observations and sources behind this message")
            }
        }
    }

    private var loadingBody: some View {
        HStack(spacing: CadenceTheme.rowGap) {
            ProgressView()
                .controlSize(.small)
                .accessibilityHidden(true)
            Text(presentation.message)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("home.coachSays.loading")
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var bodyContent: some View {
        if let weather = presentation.weather {
            weatherRow(weather)
        }
        Text(presentation.message)
            .cadenceFont(.body)
            .foregroundStyle(CadenceTheme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("home.coachSays.text")
        if !presentation.supportingRows.isEmpty && presentation.intent == .scheduled {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(presentation.supportingRows) { row in
                    HStack(spacing: 6) {
                        Text(row.title)
                            .cadenceFont(.captionSemibold)
                        Text(row.detail)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
        if !presentation.actionTitle.isEmpty, presentation.mainRoute != nil {
            Button {
                Haptics.selection()
                onPrimary()
            } label: {
                Text(presentation.actionTitle)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadencePrimaryButtonStyle())
            .accessibilityIdentifier("home.coachSays.action")
            .padding(.top, 4)
        }
        if let alternateTitle = presentation.alternateTitle,
           let alternateRoute = presentation.alternateRoute,
           !(presentation.intent == .scheduled
             && { if case .recommendation = alternateRoute { return true } else { return false } }()) {
            Button {
                Haptics.selection()
                if alternateRoute == .viewThisWeek {
                    onViewThisWeek()
                } else {
                    onAlternate()
                }
            } label: {
                Text(alternateTitle)
                    .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget)
            }
            .buttonStyle(.plain)
            .foregroundStyle(CadenceTheme.accentText)
            .cadenceFont(.bodySemibold)
            .accessibilityIdentifier("home.coachSays.alternate")
        }
    }

    private func weatherRow(_ weather: HomeCoachWeatherDisplay) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: weather.symbolName)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(weather.isUnsafe ? CadenceTheme.warning : CadenceTheme.achievement)
                .accessibilityHidden(true)
            Text(weatherText(weather))
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text("Apple Weather")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(weather.accessibilityLabel))
        .accessibilityIdentifier("home.coachSays.weather")
    }

    private func weatherText(_ weather: HomeCoachWeatherDisplay) -> String {
        if let temperature = weather.temperatureText {
            return "\(weather.conditionText) · \(temperature)"
        }
        return weather.conditionText
    }
}

/// Weekly completion strip shown below the Coach Says card. Tapping Progress
/// opens the full week; the full schedule list remains reachable below even
/// when this compact strip replaces the scheduled card.
struct HomeWeeklyCompletionStrip: View {
    let weekStart: Date
    let strength: Int
    let cardio: Int
    let yoga: Int
    let completedDayOffsets: Set<Int>
    let onProgress: () -> Void
    private var calendar: Calendar { MondayFirstCalendar.make() }

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack {
                Text("This week")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer()
                Button(action: onProgress) {
                    HStack(spacing: 2) {
                        Text("Progress")
                        Image(systemName: "chevron.right")
                            .cadenceFont(.caption)
                            .accessibilityHidden(true)
                    }
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minHeight: CadenceTheme.hitTarget)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.week.progress")
            }
            HStack(alignment: .top, spacing: 6) {
                ForEach(0..<7, id: \.self) { offset in
                    let day = calendar.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
                    let active = completedDayOffsets.contains(offset)
                    VStack(spacing: 6) {
                        Capsule()
                            .fill(active ? CadenceTheme.accent : CadenceTheme.separator)
                            .frame(height: 4)
                        Text(dayLabel(day))
                            .cadenceFont(.caption)
                            .foregroundStyle(active ? CadenceTheme.textPrimary : CadenceTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("This week: \(strength) strength, \(cardio) cardio, \(yoga) yoga"))
        .accessibilityIdentifier("home.week.completionStrip")
    }

    private func dayLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.setLocalizedDateFormatFromTemplate("EEE")
        return formatter.string(from: date)
    }
}

enum MondayFirstCalendar {
    static func make() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        return calendar
    }
}
