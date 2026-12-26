import SwiftUI
import SwiftData
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Small entry for **Other Cardio** before a live recording (feedback batch 6
/// item 3): a free-text description (e.g. "Rowing") and whether to GPS-track it.
/// Presented inside the Start Workout picker's navigation stack; `onStart` hands
/// the choice back to Home, which routes to the GPS or timer recorder.
struct OtherCardioEntryView: View {
    let onStart: (_ description: String, _ gps: Bool,
                  _ mode: CardioTrainingMode, _ intervalProtocolID: String) -> Void
    var scheduleOnly: Bool = false
    var initialScheduleDate: Date = Date()
    var onScheduled: (() -> Void)? = nil
    /// False where this only names the activity for another start page.
    var startsWorkout = true

    @Environment(AppSettings.self) private var settings
    @Environment(AppModel.self) private var model
    @State private var description = ""
    @State private var gps = false
    @State private var mode: CardioTrainingMode = .steady
    @State private var interval = CardioIntervalSelection(storedID: nil)

    var body: some View {
        Form {
            Section("Cardio") {
                TextField("Description (e.g. Rowing)", text: $description)
                    .accessibilityIdentifier("otherCardio.desc")
                Toggle("GPS tracked", isOn: $gps)
                    .accessibilityIdentifier("otherCardio.gps")
            }
            CardioModeSelectionView(mode: $mode, interval: $interval)
                .onAppear { mode = settings.lastCardioMode }
                .onChange(of: mode) { _, picked in settings.lastCardioMode = picked }
            Section {
                ScheduleWorkoutSection(
                    title: scheduleTitle,
                    payloadData: schedulePayloadData,
                    payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                    defaultDurationMinutes: scheduleDefaultMinutes,
                    hasDurationEstimate: hasScheduleEstimate,
                    initialDate: scheduleOnly ? initialScheduleDate : nil,
                    forcedOn: scheduleOnly,
                    onSaved: scheduleOnly ? { onScheduled?() } : nil)
            }
            if !scheduleOnly, startsWorkout {
                Section { HeartRateStartSection(type: .other) }
            }
            if !scheduleOnly {
                Section {
                    Button {
                        if startsWorkout { model.heartRateStart.commit() }
                        if mode == .intervals { settings.lastIntervalProtocolID = interval.protocolID }
                        onStart(description, gps, mode, interval.protocolID)
                    } label: {
                        Label {
                            Text("Start")
                        } icon: {
                            Image(systemName: "play.fill")
                                .symbolRenderingMode(.monochrome)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(CadencePrimaryButtonStyle())
                    .accessibilityIdentifier("otherCardio.start")
                } footer: {
                    Text("Records like any cardio workout; its description shows in history.")
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                .listRowBackground(Color.clear)
            }
        }
        .scrollContentBackground(.hidden)
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle("Cardio")
        .navigationBarTitleDisplayMode(.inline)
        .heartRateStartPage(.other, isActive: startsWorkout && !scheduleOnly)
        .onAppear { interval = settings.cardioIntervalSelection }
    }

    private var scheduleTitle: String {
        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = trimmed.isEmpty ? String(localized: "Other") : trimmed
        return mode == .intervals ? "\(base) · \(interval.title)" : base
    }

    private var schedulePayloadData: Data {
        (try? ScheduledWorkoutStore.encode(cardioType: .other,
                                           title: scheduleTitle)) ?? Data()
    }

    private var hasScheduleEstimate: Bool {
        mode == .intervals && interval.plan.totalDuration > 0
    }

    private var scheduleDefaultMinutes: Int {
        if mode == .intervals {
            return ScheduledWorkoutDefaults.cardioMinutes(intervalPlan: interval.plan)
        }
        return ScheduledWorkoutDefaults.fallbackMinutes
    }
}

/// "Log Workout" type chooser (feedback batch 6 item 3, extended batch 7): pick a
/// workout type to record a past session manually — **Strength** (logged as sets
/// on the normal session screen) or a cardio/interval type / Other Cardio. It lands
/// in history identically to a live recording, just flagged "Logged".
struct LogWorkoutPicker: View {
    /// Called after a workout is saved so Home can refresh / dismiss.
    var onSaved: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    private let types: [CardioType] = [.run, .walk, .cycle, .rowing, .swim, .boxing]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        LogStrengthEntryView(onDone: { dismiss(); onSaved() })
                    } label: {
                        row("dumbbell", "Strength")
                    }
                    .accessibilityIdentifier("logType.strength")
                    ForEach(types) { type in
                        NavigationLink {
                            LogCardioView(type: type) { dismiss(); onSaved() }
                        } label: {
                            row(type.symbol, type.displayName)
                        }
                        .accessibilityIdentifier("logType.\(type.rawValue)")
                    }
                    NavigationLink {
                        LogCardioView(type: .other, isOther: true) { dismiss(); onSaved() }
                    } label: {
                        row("figure.mixed.cardio", "Other Cardio")
                    }
                    .accessibilityIdentifier("logType.other")
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Log Workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                        .accessibilityIdentifier("logType.cancel")
                }
            }
        }
    }

    private func row(_ symbol: String, _ name: String) -> some View {
        HStack(spacing: CadenceTheme.rowGap) {
            Image(systemName: symbol)
                .cadenceFont(.title)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(width: CadenceTheme.rowIconColumn)
                .accessibilityHidden(true)
            Text(name)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
            Spacer(minLength: 0)
        }
        .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
    }
}

/// Manual entry for one logged cardio workout (feedback batch 6 item 3): when it
/// happened, how long, optional distance, and — for Other Cardio — a description.
struct LogCardioView: View {
    let type: CardioType
    var isOther: Bool = false
    let onSaved: () -> Void

    @Environment(\.modelContext) private var context
    @State private var date = Date()
    @State private var minutes = 30
    @State private var distanceKm = ""
    @State private var descriptionText = ""

    private var showsDistance: Bool { type.usesGPS || isOther }

    var body: some View {
        Form {
            Section {
                DatePicker("When", selection: $date)
                    .accessibilityIdentifier("log.date")
            }
            if isOther {
                Section("Description") {
                    TextField("e.g. Rowing, Yardwork", text: $descriptionText)
                        .accessibilityIdentifier("log.desc")
                }
            }
            Section("Duration") {
                HStack(spacing: CadenceTheme.rowGap) {
                    Text("Minutes")
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    TextField("30", value: $minutes, format: .number)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit().cadenceFont(.bodySemibold)
                        .frame(maxWidth: 70)
                        .accessibilityIdentifier("log.minutes")
                    Stepper("Minutes", value: $minutes, in: 1...600, step: 5)
                        .labelsHidden()
                        .accessibilityIdentifier("log.minutesStepper")
                        .accessibilityLabel("Minutes")
                        .accessibilityValue("\(minutes)")
                }
                .frame(minHeight: CadenceTheme.rowMinHeight)
            }
            if showsDistance {
                Section("Distance (optional)") {
                    HStack(spacing: CadenceTheme.rowGap) {
                        Text("Kilometers")
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        TextField("0", text: $distanceKm)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 100)
                            .accessibilityIdentifier("log.distance")
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                }
            }
            Section {
                Button { save() } label: {
                    Label("Log Workout", systemImage: "square.and.pencil")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle())
                .accessibilityIdentifier("log.save")
            }
            .listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle("Log \(isOther ? "Other Cardio" : type.displayName)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func save() {
        let meters = Double(distanceKm.replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespaces)).map { $0 * 1000 }
        _ = try? WorkoutRepository.saveLoggedCardio(
            type: type, start: date, durationSeconds: Double(minutes) * 60,
            distanceMeters: (meters ?? 0) > 0 ? meters : nil,
            customTitle: isOther ? descriptionText : nil, in: context)
        onSaved()
    }
}
