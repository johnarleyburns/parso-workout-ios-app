import SwiftUI
import CadenceCore

/// How someone with a Garmin watch uses Cladiron, without paying for anything.
struct GarminGuideView: View {
    var body: some View {
        List {
            Section {
                Text("Keep recording on your Garmin. Cladiron counts those workouts toward your distance goals, race plan and weekly activity. There is no account to make and nothing to pay.")
            }
            Section {
                step(1, "In the Garmin Connect app, open More, Settings, Connected Apps, Apple Health, and connect.")
                step(2, "Allow everything Apple Health asks about, above all Workouts and Heart Rate.")
                step(3, "In Cladiron, make sure it may read workouts from Health.")
                NavigationLink("Apple Watch and Health settings") { AppleWatchAndHealthSettingsView() }
            } header: {
                Text("Get every workout by itself")
            } footer: {
                Text("After your watch syncs with Garmin Connect, the workout shows up here with its time, distance and heart rate. Garmin leaves out the map, so splits and best times need the file, below.")
            }
            Section {
                step(1, "Sign in at connect.garmin.com and open the activity.")
                step(2, "Open the gear menu and choose Export File, or Export Original.")
                step(3, "Open the download with Cladiron from the share menu, or choose it on the import page. It can stay zipped.")
                NavigationLink("Import activities") { ActivityImportView() }
                    .accessibilityIdentifier("garmin.import")
            } header: {
                Text("Add the map, splits and best times")
            } footer: {
                Text("The map is added to the workout you already have, not to a second copy. To bring in years at once, the import page explains Garmin's full export.")
            }
            Section {
                step(1, "On the watch, open the heart rate widget and turn on Broadcast Heart Rate. It is in the options or the sensor settings, depending on the model.")
                step(2, "In Cladiron, open Heart rate sensors and pick your watch.")
                NavigationLink("Heart rate sensors") { HRMSettingsView() }
                    .accessibilityIdentifier("garmin.sensors")
            } header: {
                Text("Live heart rate while you lift")
            } footer: {
                Text("Works with Garmin watches that broadcast over Bluetooth. Older ones broadcast only over ANT+, which iPhone cannot receive.")
            }
            Section {
                Text("Open an activity recorded here, tap Share, and send the FIT file to connect.garmin.com with Import Data.")
            } header: {
                Text("Send a Cladiron workout to Garmin")
            }
        }
        .cadenceFont(.body)
        .navigationTitle("Garmin watch")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("garminGuide")
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(verbatim: "\(number)").cadenceFont(.bodySemibold).foregroundStyle(CadenceTheme.accentText)
            Text(text)
        }
        .accessibilityElement(children: .combine)
    }
}
