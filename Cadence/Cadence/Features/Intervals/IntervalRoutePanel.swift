import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The live route of a GPS interval session: the same map as the steady cardio
/// screen, plus distance and pace, without replacing the countdown.
struct IntervalRoutePanel: View {
    let location: LocationTracker
    let recorder: CardioRecorder?

    private var distanceMeters: Double { recorder?.distanceMeters ?? 0 }
    private var paceSecPerKm: Double? {
        recorder.flatMap {
            CardioMath.paceSecPerKm(distanceMeters: $0.distanceMeters, seconds: TimeInterval($0.elapsed))
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            OutdoorRouteCard(location: location, recorder: recorder, height: 320, identifier: "interval.map")

            CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                Label(Format.distance(distanceMeters), systemImage: "location.fill")
                Label(CardioMath.formatPace(secPerKm: paceSecPerKm), systemImage: "speedometer")
            }
            .cadenceFont(.captionSemibold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("interval.gpsMetrics")
        }
        .padding(12)
        .background(Color.black.opacity(0.22),
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
    }
}
