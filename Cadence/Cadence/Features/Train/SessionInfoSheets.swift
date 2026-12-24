import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

// MARK: - Live HR band + weight-accounting help sheets
//
// Extracted from `SessionView` (field test 2026-08-19 #4): the band reads
// `model.hrm`, which changes once a second while a strap or watch is connected.
// Leaving it inline made every heartbeat invalidate the whole session body —
// every exercise card, every sheet closure, the exercise picker included. As its
// own view the observation is scoped to the band alone.

/// Compact right-aligned live heart rate for the elapsed-time line. The full
/// Watch status/reconnect controls live behind the adjacent info button rather
/// than occupying rows on the workout page.
struct SessionLiveHRInline: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { context in
            if let bpm = bpm(now: context.date) {
                HStack(spacing: 5) {
                    Image(systemName: "heart.fill")
                        .cadenceFont(.caption)
                        .foregroundStyle(.red)
                    Text("\(Int(bpm)) bpm")
                        .cadenceFont(.bodySemiboldMonospaced)
                        .monospacedDigit()
                }
            }
        }
    }

    private func bpm(now: Date) -> Double? {
        if model.hrm.source == .appleWatch,
           !model.watchHRConnection.isSampleFresh(now: now) {
            return nil
        }
        return model.hrm.currentBPM
    }
}

/// Heart rate at the far left of the strength top bar, beside the progress bar.
/// Always there during a workout: a dash means no current reading, and tapping
/// opens Connect Heart Rate. Its own view, so a heartbeat redraws only this.
struct StrengthTopBarHeartRate: View {
    let onTap: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        TimelineView(.periodic(from: .now, by: 2)) { context in
            let bpm = bpm(now: context.date)
            Button(action: onTap) {
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                        .cadenceFont(.caption)
                        .foregroundStyle(bpm == nil ? CadenceTheme.textTertiary : CadenceTheme.destructive)
                    Text(verbatim: bpm.map { "\(Int($0))" } ?? "–")
                        .cadenceFont(.bodySemiboldMonospaced)
                        .foregroundStyle(bpm == nil ? CadenceTheme.textSecondary : CadenceTheme.textPrimary)
                        .fixedSize()
                }
                .frame(minWidth: CadenceTheme.hitTarget, minHeight: CadenceTheme.hitTarget, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(Text("Heart rate"))
            .accessibilityValue(bpm.map { Text("\(Int($0)) beats per minute") } ?? Text("No heart rate yet"))
            .accessibilityHint(Text("Connects or reconnects heart rate from your Apple Watch"))
            .accessibilityIdentifier("strength.heartRate")
        }
    }

    private func bpm(now: Date) -> Double? {
        if model.hrm.source == .appleWatch, !model.watchHRConnection.isSampleFresh(now: now) { return nil }
        return model.hrm.currentBPM
    }
}

struct SessionLiveHRBand: View {
    @Environment(AppModel.self) private var model
    var sessionID: UUID? = nil
    /// Guided warm-up/cool-down shows an explicit state before any fresh sample.
    var showsEmptyState = false

    @ViewBuilder
    var body: some View {
        VStack(spacing: 0) {
            TimelineView(.periodic(from: .now, by: 5)) { context in
                // Never show a frozen injected Watch value.
                if model.hrm.source == .appleWatch,
                   !model.watchHRConnection.isSampleFresh(now: context.date) {
                    noReading
                } else if let bpm = model.hrm.currentBPM {
                    band(bpm)
                } else {
                    noReading
                }
            }
            if model.watchHRConnection.identity != nil { watchRow }
            if let sessionID, let text = model.watchHRFinalizationStatusText(sessionID: sessionID) {
                Label(text, systemImage: "arrow.triangle.2.circlepath")
                    .cadenceFont(.caption).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12).padding(.vertical, 4)
                    .accessibilityIdentifier("session.watch.hrFinalization")
            }
        }
    }

    @ViewBuilder
    private var noReading: some View {
        if showsEmptyState {
            Label("No heart rate yet", systemImage: "heart.slash")
                .cadenceFont(.captionMedium)
                .padding(.horizontal, 12).padding(.vertical, 4)
                .accessibilityIdentifier("session.hr.none")
        }
    }

    /// Truthful Watch link status, real reading age, and the repair action,
    /// available in the live workout (not only the preflight screen).
    private var watchRow: some View {
        TimelineView(.periodic(from: .now, by: 5)) { context in
            HStack(spacing: 8) {
                Image(systemName: "applewatch").cadenceFont(.caption)
                VStack(alignment: .leading, spacing: 0) {
                    Text(model.watchHRStatusText).cadenceFont(.captionSemibold)
                    if let end = model.watchLastSampleEnd {
                        Text("Last reading \(max(0, Int(context.date.timeIntervalSince(end)))) s ago")
                            .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                Spacer()
                Button("Connect") { model.startWatchStrength() }
                    .cadenceFont(.caption).buttonStyle(.bordered)
                    .accessibilityHint("Connects or reconnects heart rate from your Apple Watch")
                    .accessibilityIdentifier("session.watch.reconnect")
            }
            .padding(.horizontal, 12).padding(.vertical, 4)
            .accessibilityElement(children: .contain)
        }
    }

    private func band(_ bpm: Double) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "heart.fill").cadenceFont(.caption).foregroundStyle(.red)
            Text("\(Int(bpm)) bpm").cadenceFont(.captionMedium).monospacedDigit()
            if let battery = model.hrm.battery {
                Image(systemName: battery <= 10 ? "battery.0" : "battery.75")
                    .cadenceFont(.caption).foregroundStyle(battery <= 10 ? Color.red : CadenceTheme.textSecondary)
                Text("\(battery)%").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            }
            if model.hrm.criticalBattery {
                Image(systemName: "exclamationmark.triangle.fill")
                    .cadenceFont(.caption).foregroundStyle(.red)
            }
            Spacer()
        }
        .padding(.horizontal, 12).padding(.vertical, 4)
        .cadenceGlass(in: Rectangle(), fallback: .ultraThinMaterial)
    }
}

extension SessionView {
    var weightInfoSheet: some View {
        NavigationStack {
            ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
                if let ex = inlineExercise {
                    switch ex.resolvedLoadAccountingMode {
                    case .barbell:
                        Text("Barbell Weight").cadenceFont(.bodySemibold)
                        Text("Enter the added plate load only. The bar weight (\(Format.weight(ex.effectiveDefaultBarWeightKg, unit: settings.unit))) is added automatically for calculations.\n\nEnter 0 when using only the bar or bodyweight. Bar weight is added separately for barbell calculations.")
                            .cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
                    case .bodyweight:
                        Text("Bodyweight Exercise").cadenceFont(.bodySemibold)
                        Text("Enter 0 when using only your bodyweight. Enter a positive value for added weight (e.g., weighted vest, dip belt).\n\nThe app tracks added load; bodyweight is yours alone.")
                            .cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
                    case .dualDumbbell, .isolateralDumbbell:
                        Text("Dumbbell Weight").cadenceFont(.bodySemibold)
                        Text("Enter the total weight lifted across both dumbbells. For a one-arm or single-dumbbell movement, enter only the weight used. The app uses this total as entered and never doubles it.")
                            .cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
                    case .singleDumbbell:
                        Text("Dumbbell Weight").cadenceFont(.bodySemibold)
                        Text("Enter the weight of the single dumbbell used. This exercise uses one dumbbell at a time (e.g., goblet squat, skullcrusher).\n\nThe entered weight is used as-is for calculations.")
                            .cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
                    case .dualKettlebell, .isolateralKettlebell:
                        Text("Kettlebell Weight").cadenceFont(.bodySemibold)
                        Text("Enter the total weight lifted across both kettlebells. For a one-arm or single-kettlebell movement, enter only the weight used. The app uses this total as entered and never doubles it.")
                            .cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
                    case .singleKettlebell:
                        Text("Kettlebell Weight").cadenceFont(.bodySemibold)
                        Text("Enter the weight of the single kettlebell used. This exercise uses one kettlebell at a time (e.g., swing, snatch, Turkish get-up).\n\nThe entered weight is used as-is for calculations.")
                            .cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
                    case nil:
                        Text("Weight Entry").cadenceFont(.bodySemibold)
                        Text("Enter the weight as you would normally. This exercise uses standard weight accounting — what you enter is what's used for PRs, volume, and trends.")
                            .cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
                    }
                } else {
                    Text("Weight Entry").cadenceFont(.bodySemibold)
                    Text("Enter the total weight you lifted. For barbell exercises, enter the plate load — the bar weight is added automatically. For dumbbell and kettlebell exercises, enter the total across the weights used; the app never doubles it.")
                        .cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
                }
            }
            .padding(CadenceTheme.pagePaddingCompact)
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Weight Help").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { showWeightInfo = false } } }
        }
        .presentationDetents([.medium])
    }
    var kettlebellInfoSheet: some View {
        NavigationStack {
            ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
                Text("Kettlebell Weight Entry").cadenceFont(.bodySemibold)
                Text("Enter the total weight lifted. With two kettlebells, add their weights together. With one kettlebell, enter its weight. The app uses the total as entered for volume, records and trends; it never doubles the weight.")
                    .cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
            }
            .padding(CadenceTheme.pagePaddingCompact)
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Kettlebell Help").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { CadenceToolbarIconButton(systemImage: "checkmark", label: "Got it") { showKettlebellInfo = false } } }
        }
        .presentationDetents([.medium, .large])
    }
    var dumbbellInfoSheet: some View {
        NavigationStack {
            ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
                Text("Dumbbell Weight Entry").cadenceFont(.bodySemibold)
                Text("Enter the total weight lifted. With two dumbbells, add their weights together. With one dumbbell or a one-arm movement, enter the weight used. Isolateral and isometric movements also use the entered total without doubling for comparisons. This total is used for volume, records and trends.")
                    .cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
            }
            .padding(CadenceTheme.pagePaddingCompact)
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Dumbbell Help").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { CadenceToolbarIconButton(systemImage: "checkmark", label: "Got it") { showDumbbellInfo = false } } }
        }
        .presentationDetents([.medium, .large])
    }
}
