import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension IntervalSetupView {
    var topBar: some View {
        HStack {
            CadenceCircleButton(systemImage: "chevron.left", label: "Back",
                                accessibilityIdentifier: "interval.cancel") {
                if screen == .picker || type == .boxing {
                    dismiss()
                } else {
                    screen = .picker
                }
            }
            Spacer(minLength: 0)
            CadenceCircleButton(systemImage: "slider.horizontal.3", label: "Options",
                                accessibilityIdentifier: "interval.options") {
                showingOptions = true
            }
        }
    }

    var titleBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titleText)
                .cadenceFont(.screenTitle)
                .foregroundStyle(CadenceTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("interval.setup.title")
            Text(subtitleText)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    var titleText: LocalizedStringKey {
        switch screen {
        case .picker: return "Intervals"
        case .boxing: return "Boxing"
        case .custom: return "Custom"
        }
    }

    var subtitleText: LocalizedStringKey {
        switch screen {
        case .picker: return "Pick a protocol"
        case .boxing: return "Set your rounds"
        case .custom: return "Rounds, work, rest"
        }
    }

    var protocolList: some View {
        RedesignGroupedCard {
            ForEach(Array(presets.enumerated()), id: \.element.id) { index, preset in
                presetRow(preset)
                Divider().overlay(CadenceTheme.separator)
                if index == presets.count - 1 {
                    specialRow(title: "Boxing", subtitle: boxingSubtitle,
                               identifier: "interval.protocol.boxing") {
                        screen = .boxing
                    }
                    Divider().overlay(CadenceTheme.separator)
                    specialRow(title: "Custom", subtitle: String(localized: "Rounds, work, rest"),
                               identifier: "interval.protocol.custom") {
                        screen = .custom
                    }
                }
            }
        }
        .accessibilityIdentifier("interval.protocols")
    }

    var boxingSubtitle: String {
        let defaults = BoxingIntervalPolicy.phoneDefaults
        let plan = BoxingIntervalPolicy.plan(
            rounds: defaults.rounds, workSeconds: defaults.workSeconds,
            restSeconds: defaults.restSeconds, warmupMinutes: 0, cooldownMinutes: 0)
        let minutes = max(1, Int((plan.totalDuration / 60).rounded()))
        return "\(defaults.rounds) × \(shortDuration(defaults.workSeconds)) / \(shortDuration(defaults.restSeconds)) · ~ \(minutes) min"
    }

    func shortDuration(_ seconds: Int) -> String {
        if seconds >= 60, seconds % 60 == 0 { return "\(seconds / 60) min" }
        return "\(seconds) s"
    }

    func presetRow(_ preset: Preset) -> some View {
        let selected = selectedID == preset.id
        return HStack(spacing: 8) {
            Button {
                Haptics.selection()
                selectedID = preset.id
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(preset.title)
                        .cadenceFont(.bodyMedium)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(preset.subtitle)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("interval.preset.\(preset.id)")
            .accessibilityAddTraits(selected ? .isSelected : [])

            Button {
                infoPreset = preset
            } label: {
                Image(systemName: "info.circle")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(width: CadenceTheme.hitTarget, height: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("About \(preset.title)")

            Image(systemName: "chevron.right")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(selected ? CadenceTheme.cardio : CadenceTheme.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(minHeight: CadenceTheme.rowMinHeight)
    }

    func specialRow(title: LocalizedStringKey, subtitle: String,
                            identifier: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .cadenceFont(.bodyMedium)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Text(verbatim: subtitle)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    func editorList(mode: Screen) -> some View {
        let rows: [RedesignBoxingRow] = RedesignIntervalsPresenter.boxingRows(
            rounds: rounds, workSeconds: workSec, restSeconds: restSec,
            warmupMinutes: warmupMin, cooldownMinutes: cooldownMin)
        return RedesignGroupedCard {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                RedesignPickerRow(title: LocalizedStringKey(row.title),
                                  value: row.value,
                                  identifier: "interval.editor.\(row.id)") {
                    switch row.id {
                    case "rounds": editingField = .rounds
                    case "round": editingField = .round
                    case "rest": editingField = .rest
                    case "warmup": editingField = .warmup
                    default: editingField = .cooldown
                    }
                }
                if index < rows.count - 1 {
                    Divider().overlay(CadenceTheme.separator)
                }
            }
        }
        .accessibilityIdentifier(mode == .boxing ? "boxing.editor" : "interval.custom.editor")
    }

    @ViewBuilder
    func editorSheet(for field: EditorField) -> some View {
        switch field {
        case .rounds:
            CardioNumberPickerSheet(
                title: "Rounds", value: $rounds,
                range: BoxingIntervalPolicy.roundRange, step: 1,
                formatter: { "\($0)" }, onClose: { editingField = nil })
        case .round:
            CardioNumberPickerSheet(
                title: "Round", value: $workSec,
                range: BoxingIntervalPolicy.workRange,
                step: type == .boxing ? BoxingIntervalPolicy.phoneStepSeconds : 5,
                formatter: formatMinSec, onClose: { editingField = nil })
        case .rest:
            CardioNumberPickerSheet(
                title: "Rest", value: $restSec,
                range: BoxingIntervalPolicy.restRange,
                step: type == .boxing ? BoxingIntervalPolicy.phoneStepSeconds : 5,
                formatter: formatMinSec, onClose: { editingField = nil })
        case .warmup:
            CardioNumberPickerSheet(
                title: "Warm-up", value: $warmupMin, range: 0...20, step: 1,
                formatter: { "\($0) min" }, onClose: { editingField = nil })
        case .cooldown:
            CardioNumberPickerSheet(
                title: "Cool-down", value: $cooldownMin, range: 0...20, step: 1,
                formatter: { "\($0) min" }, onClose: { editingField = nil })
        }
    }

    func formatMinSec(_ totalSec: Int) -> String {
        if totalSec >= 60, totalSec % 60 == 0 { return "\(totalSec / 60) min" }
        return "\(totalSec / 60):\(String(format: "%02d", totalSec % 60))"
    }
}
