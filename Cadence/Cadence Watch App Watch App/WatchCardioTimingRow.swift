import SwiftUI
import CadenceCore

/// One active-cardio row with elapsed time far left and remaining time far
/// right, used for every defined-duration workout including intervals.
struct WatchCardioTimingRow: View {
    let elapsedText: String
    let remainingText: String
    var elapsedIdentifier: String = "watch.cardio.elapsed"
    var remainingIdentifier: String = "watch.cardio.remaining"

    var body: some View {
        HStack(spacing: 4) {
            Text(verbatim: elapsedText)
                .accessibilityLabel(Text("Elapsed \(elapsedText)"))
                .accessibilityIdentifier(elapsedIdentifier)
            Spacer(minLength: 4)
            Text(verbatim: remainingText)
                .accessibilityLabel(Text("Remaining \(remainingText)"))
                .accessibilityIdentifier(remainingIdentifier)
        }
        .watchBodySemibold()
        .monospacedDigit()
        .foregroundStyle(WatchTone.primary)
    }
}
