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
                            title: selected ? shortName(for: unit) : String(localized: "Weight"),
                            subtitle: selected ? String(localized: "Selected") : shortName(for: unit),
                            fill: selected ? WatchTone.accentSoft : WatchTone.surface,
                            showsCheck: selected,
                            titleColor: selected ? WatchTone.accent : WatchTone.primary
)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("watchUnits.weight.\(unit.rawValue)")
                }
                ForEach([DistanceUnitPreference.miles, .kilometers]) { du in
                    let selected = appSettings.distanceUnit == du
                    Button {
                        WatchHaptics.tap()
                        appSettings.distanceUnit = du
                        sendSetDistanceUnit(du)
                        dismiss()
                    } label: {
                        WatchTitleSubtitleCard(
                            title: selected ? shortName(for: du) : String(localized: "Distance"),
                            subtitle: selected ? String(localized: "Selected") : shortName(for: du),
                            fill: selected ? WatchTone.accentSoft : WatchTone.surface,
                            showsCheck: selected,
                            titleColor: selected ? WatchTone.accent : WatchTone.primary
)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("watchUnits.distance.\(du.rawValue)")
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchUnits.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Units")
    }

    private func shortName(for unit: MeasurementUnitPreference) -> String {
        switch unit {
        case .kilograms: return String(localized: "Kilograms")
        case .pounds: return String(localized: "Pounds")
        }
    }

    private func shortName(for unit: DistanceUnitPreference) -> String {
        switch unit {
        case .kilometers: return String(localized: "Kilometers")
        case .miles: return String(localized: "Miles")
        }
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
