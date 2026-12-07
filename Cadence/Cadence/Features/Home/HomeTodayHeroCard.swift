import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct HomeTodayHeroCard: View {
    let title: String
    let tag: String
    let estimatedMinutes: Int?
    let reason: String?
    let rationale: SuggestedWorkoutRationale?
    let citationIDs: [String]
    let summary: DaySummary?
    let unit: MeasurementUnitPreference
    let strengthRequestState: TodayRequestCardState
    let onRequestSuggestion: () -> Void
    let onStart: () -> Void
    let onChooseAnother: () -> Void
    let onViewSummary: () -> Void
    let onAddSomething: () -> Void
    @State private var rationalePresented = false
    @State private var durationInfoPresented = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(tag, systemImage: "sparkles")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(CadenceTheme.accent)
                Spacer()
                if let estimatedMinutes {
                    Button {
                        durationInfoPresented = true
                    } label: {
                        Text("≈ \(estimatedMinutes) min")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Estimated duration, \(estimatedMinutes) minutes")
                    .sheet(isPresented: $durationInfoPresented) {
                        Text("Duration estimate")
                            .font(.headline)
                            .padding(.top)
                        Text("Based on the planned sets and your recent pace. Actual time varies with rest and transitions.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding()
                            .presentationDetents([.height(180)])
                    }
                }
            }

            if let summary, tag == String(localized: "Done for today") {
                doneSummary(summary)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    if title != tag && tag != String(localized: "Recovery day") {
                        Text(title)
                            .font(.title3.weight(.bold))
                            .lineLimit(2)
                            .truncationMode(.tail)
                    }

                    if let reason {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(reason)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                                .truncationMode(.tail)
                            if !citationIDs.isEmpty {
                                CoachSourcesLink(
                                    citationIds: citationIDs,
                                    contexts: Dictionary(uniqueKeysWithValues: citationIDs.map {
                                        ($0, String(localized: "Why this workout"))
                                    }),
                                    identifier: "home.hero.science")
                            }
                        }
                    }

                }

                if let rationale {
                    Button {
                        rationalePresented = true
                    } label: {
                        Label("Why this workout", systemImage: "questionmark.circle")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(CadenceTheme.link)
                    .accessibilityIdentifier("home.hero.whyWorkout")
                    .sheet(isPresented: $rationalePresented) {
                        RecommendationRationaleSheet(rationale: rationale, citationIDs: citationIDs)
                    }
                }

                if tag == String(localized: "Loading") {
                    let display = TodayRequestCardPresenter.make(
                        title: String(localized: "Suggest a strength workout"),
                        state: strengthRequestState, resultSummary: nil)
                    VStack(spacing: 8) {
                        Button(display.buttonLabel) { onRequestSuggestion() }
                            .buttonStyle(.borderedProminent)
                            .tint(CadenceTheme.accent)
                            .disabled(!display.isTappable)
                            .accessibilityLabel(display.accessibilityLabel)
                            .accessibilityIdentifier("home.hero.request")
                        if display.isLoading {
                            ProgressView()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
                } else if tag == String(localized: "Recovery day") {
                    Button("Easy options", action: onChooseAnother)
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                } else {
                    Button(action: onStart) {
                        Label(tag == "In progress" ? "Resume" : "Start Workout",
                              systemImage: tag == String(localized: "In progress") ? "play.fill" : "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(CadenceTheme.accent)
                    .controlSize(.large)
                    .accessibilityIdentifier("home.hero.start")

                    Button("Choose another", action: onChooseAnother)
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.plain)
                    .foregroundStyle(CadenceTheme.link)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard(.hero)
        .accessibilityIdentifier("home.hero")
    }

    private func doneSummary(_ summary: DaySummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                Text(summary.title)
                    .font(.title3.weight(.bold))
                HStack(spacing: 12) {
                    fact("\(summary.setCount)", "sets")
                    fact(WorkoutMath.tonnageLabel(volumeKg: summary.volumeKg, unit: unit), "volume")
                    if let duration = summary.durationMinutes {
                        fact(String(localized: "\(duration) min"), "duration")
                    }
                }
                if let bestPR = summary.bestPR {
                    Label(bestPR, systemImage: "trophy.fill")
                        .foregroundStyle(CadenceTheme.achievement)
                        .font(.subheadline.weight(.semibold))
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Done for today. \(summary.setCount) sets, \(WorkoutMath.tonnageLabel(volumeKg: summary.volumeKg, unit: unit)).")

            HStack(spacing: 18) {
                Button {
                    onViewSummary()
                } label: {
                    Text("View summary")
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                Button("Do more", action: onAddSomething)
                    .buttonStyle(.plain)
                    .foregroundStyle(CadenceTheme.link)
            }
        }
        .accessibilityIdentifier("home.hero.done")
    }


    private func fact(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.headline.monospacedDigit())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }
}
