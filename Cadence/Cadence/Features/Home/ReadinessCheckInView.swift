import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct ReadinessCheckInView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var muscleSoreness: Int
    @State private var fatigueEnergy: Int
    @State private var sleepQuality: Int
    @State private var stressMood: Int
    @State private var painOrIllness: Bool
    let existing: ReadinessEntry?

    init(existing: ReadinessEntry? = nil) {
        self.existing = existing
        _muscleSoreness = State(initialValue: existing?.muscleSoreness ?? 3)
        _fatigueEnergy = State(initialValue: existing?.fatigueEnergy ?? 3)
        _sleepQuality = State(initialValue: existing?.sleepQuality ?? 3)
        _stressMood = State(initialValue: existing?.stressMood ?? 3)
        _painOrIllness = State(initialValue: existing?.hasPainOrIllnessConcern ?? false)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    rating(String(localized: "Muscle soreness"), value: $muscleSoreness,
                           low: String(localized: "Very sore"), high: String(localized: "No soreness"))
                    rating(String(localized: "Energy"), value: $fatigueEnergy,
                           low: String(localized: "Exhausted"), high: String(localized: "Full of energy"))
                    rating(String(localized: "Sleep"), value: $sleepQuality,
                           low: String(localized: "Terrible"), high: String(localized: "Great"))
                    rating(String(localized: "Stress / mood"), value: $stressMood,
                           low: String(localized: "Very stressed"), high: String(localized: "Relaxed"))
                } header: {
                    Text("How are you today?")
                } footer: {
                    Text("This is optional context for Cladiron's coach. It can suggest a lighter session, but it never diagnoses or forces a change.")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }

                Section {
                    Toggle("Pain or illness concern", isOn: $painOrIllness)
                        .accessibilityIdentifier("readiness.painOrIllness")
                } footer: {
                    Text("If this is selected, take care of yourself and consider professional advice. The coach will avoid presenting hard recommendations.")
                }

                Section {
                    Button(existing == nil ? "Save check-in" : "Update check-in") {
                        save()
                    }
                    .buttonStyle(CadencePrimaryButtonStyle())
                    .accessibilityIdentifier("readiness.save")
                }
            }
            .navigationTitle(existing == nil ? "Readiness" : "Update readiness")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                }
            }
        }
    }

    private func rating(_ title: String, value: Binding<Int>, low: String, high: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: CadenceTheme.rowGap) {
                Text(title)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer(minLength: 0)
                Text("\(value.wrappedValue)/5")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .monospacedDigit()
            }
            Slider(value: Binding(
                get: { Double(value.wrappedValue) },
                set: { value.wrappedValue = Int($0.rounded()) }),
                   in: 1...5, step: 1)
            HStack(spacing: CadenceTheme.rowGap) {
                Text(low)
                Spacer(minLength: 0)
                Text(high)
            }
            .cadenceFont(.caption)
            .foregroundStyle(CadenceTheme.textSecondary)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("readiness.\(title.lowercased().replacingOccurrences(of: " ", with: "."))")
    }

    private func save() {
        guard ReadinessCheckInPresenter.validate(
            muscleSoreness: muscleSoreness, fatigueEnergy: fatigueEnergy,
            sleepQuality: sleepQuality, stressMood: stressMood) else { return }
        let entry = existing ?? ReadinessEntry(date: Date())
        entry.date = Date()
        entry.muscleSoreness = muscleSoreness
        entry.fatigueEnergy = fatigueEnergy
        entry.sleepQuality = sleepQuality
        entry.stressMood = stressMood
        entry.hasPainOrIllnessConcern = painOrIllness
        entry.updatedAt = Date()
        if existing == nil { context.insert(entry) }
        try? context.save()
        NotificationCenter.default.post(name: .readinessCheckInChanged, object: nil)
        dismiss()
    }
}
