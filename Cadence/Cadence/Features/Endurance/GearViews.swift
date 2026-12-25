import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct GearRow: View {
    let item: GearItem
    let meters: Double
    let unit: DistanceUnitPreference

    private var isWorn: Bool { item.replaceAtMeters.map { meters >= $0 } ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: item.kind == .shoes ? "shoe" : "bicycle").accessibilityHidden(true)
                Text(verbatim: item.name)
                Spacer(minLength: 8)
                Text(verbatim: DistanceFormat.total(meters, unit: unit)).monospacedDigit()
                    .foregroundStyle(isWorn ? CadenceTheme.warning : CadenceTheme.textSecondary)
            }
            if item.isRetired {
                Text("Retired").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            } else if isWorn {
                Text("Past the distance you set. Time to look at a new pair.").cadenceFont(.caption).foregroundStyle(CadenceTheme.warning)
            } else if item.isDefault {
                Text("Used for new workouts").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct GearEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @State var item: GearItem
    let onSaved: () -> Void
    @State private var starting = 0.0
    @State private var replaceAt = 0.0
    @State private var remind = false
    @State private var deletePresented = false

    private var unit: DistanceUnitPreference { settings.distanceUnit }
    private var isNew: Bool { !ActivityPreferences.shared.gear.contains { $0.id == item.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $item.name).accessibilityIdentifier("gear.name")
                    Picker("Kind", selection: $item.kind) {
                        Text("Shoes").tag(GearItem.Kind.shoes)
                        Text("Bike").tag(GearItem.Kind.bike)
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    LabeledContent("Distance already on it") {
                        HStack(spacing: 4) {
                            TextField("0", value: $starting, format: .number.precision(.fractionLength(0...1)))
                                .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                                .accessibilityLabel("Distance already on it")
                            Text(verbatim: unit.abbreviation).foregroundStyle(CadenceTheme.textSecondary)
                        }
                    }
                    Toggle("Tell me when it is worn", isOn: $remind)
                    if remind {
                        LabeledContent("After") {
                            HStack(spacing: 4) {
                                TextField("0", value: $replaceAt, format: .number.precision(.fractionLength(0)))
                                    .keyboardType(.numberPad).multilineTextAlignment(.trailing)
                                    .accessibilityLabel("Distance when worn")
                                Text(verbatim: unit.abbreviation).foregroundStyle(CadenceTheme.textSecondary)
                            }
                        }
                    }
                } footer: {
                    if remind { Text("You pick the distance. The note shows on the Distance and races page.") }
                }
                Section {
                    Toggle("Use for new workouts", isOn: $item.isDefault).disabled(item.isRetired)
                    if !isNew { Toggle("Retired", isOn: $item.isRetired) }
                } footer: {
                    Text("New workouts get it by themselves, including ones from a Garmin or other watch. You can change it on any activity's page.")
                }
                if !isNew {
                    Button("Delete", role: .destructive) { deletePresented = true }
                }
            }
            .cadenceFont(.body)
            .navigationTitle(isNew ? "New gear" : "Edit gear")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Save") { save() }
                        .disabled(item.name.trimmingCharacters(in: .whitespaces).isEmpty)
                        .accessibilityIdentifier("gear.save")
                }
            }
            .confirmationDialog("Delete this gear?", isPresented: $deletePresented, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    ActivityPreferences.shared.deleteGear(item.id)
                    onSaved()
                    dismiss()
                }
            } message: {
                Text("Your workouts stay. They just no longer list it.")
            }
            .onAppear {
                let scale = DistanceFormat.unitMeters(unit)
                starting = (item.startingMeters / scale * 10).rounded() / 10
                remind = item.replaceAtMeters != nil
                replaceAt = item.replaceAtMeters.map { ($0 / scale).rounded() } ?? (unit == .miles ? 400 : 650)
            }
        }
    }

    private func save() {
        let scale = DistanceFormat.unitMeters(unit)
        item.name = item.name.trimmingCharacters(in: .whitespaces)
        item.startingMeters = max(0, starting) * scale
        item.replaceAtMeters = remind && replaceAt > 0 ? replaceAt * scale : nil
        ActivityPreferences.shared.saveGear(item)
        onSaved()
        dismiss()
    }
}

/// Which shoes or bike one activity used.
struct ActivityGearPicker: View {
    let workout: CardioWorkout
    @Environment(\.modelContext) private var context
    @State private var preferences = ActivityPreferences.shared

    var body: some View {
        let current = workout.activityDetail.gearID
        let choices = preferences.gear.filter {
            $0.kind == GearItem.kind(for: workout.typeValue) && (!$0.isRetired || $0.id == current)
        }
        if !choices.isEmpty {
            Section {
                Picker(GearItem.kind(for: workout.typeValue) == .bike ? "Bike" : "Shoes", selection: Binding(
                    get: { choices.contains { $0.id == current } ? current : nil },
                    set: { id in
                        var detail = workout.activityDetail
                        detail.gearID = id
                        detail.gearChosen = true
                        workout.activityDetail = detail
                        workout.updatedAt = Date()
                        try? context.save()
                    })) {
                    Text("None").tag(UUID?.none)
                    ForEach(choices) { Text(verbatim: $0.name).tag(UUID?.some($0.id)) }
                }
                .cadenceFont(.body)
                .accessibilityIdentifier("cardioDetail.gear")
            }
        }
    }
}
