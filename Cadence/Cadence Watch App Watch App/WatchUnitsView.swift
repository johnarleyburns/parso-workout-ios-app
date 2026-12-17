import SwiftUI
import WatchConnectivity
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct WatchUnitsView: View {
    @Environment(\.dismiss) private var dismiss
    let appSettings: AppSettings

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(MeasurementUnitPreference.allCases) { unit in
                    let selected = appSettings.unit == unit
                    Button {
                        WatchHaptics.tap()
                        appSettings.unit = unit
                        sendSetUnit(unit)
                        dismiss()
                    } label: {
                        WatchTitleSubtitleCard(
                            title: selected ? unit.displayName : String(localized: "Weight"),
                            subtitle: selected ? String(localized: "Selected") : unit.displayName,
                            fill: selected ? WatchTone.accentSoft : WatchTone.surface,
                            showsCheck: selected,
                            titleColor: selected ? WatchTone.accent : WatchTone.primary
)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("watchUnits.weight.\(unit.rawValue)")
                }
                ForEach(DistanceUnitPreference.allCases) { du in
                    let selected = appSettings.distanceUnit == du
                    Button {
                        WatchHaptics.tap()
                        appSettings.distanceUnit = du
                        sendSetDistanceUnit(du)
                        dismiss()
                    } label: {
                        WatchTitleSubtitleCard(
                            title: selected ? du.displayName : String(localized: "Distance"),
                            subtitle: selected ? String(localized: "Selected") : du.displayName,
                            fill: selected ? WatchTone.accentSoft : WatchTone.surface,
                            showsCheck: selected,
                            titleColor: selected ? WatchTone.accent : WatchTone.primary
)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("watchUnits.distance.\(du.rawValue)")
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("Units")
    }

    private func sendSetUnit(_ unit: MeasurementUnitPreference) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        WCSession.default.transferUserInfo([
            "action": "set_unit",
            "value": unit.rawValue,
        ])
    }

    private func sendSetDistanceUnit(_ unit: DistanceUnitPreference) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        WCSession.default.transferUserInfo([
            "action": "set_distance_unit",
            "value": unit.rawValue,
        ])
    }
}
