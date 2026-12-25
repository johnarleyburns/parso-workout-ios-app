import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

extension WatchCardioSetupView {
    @ViewBuilder
    var swimOptions: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !gpsOn {
                Text("Pool length")
                    .watchCaptionSemibold()
                HStack(spacing: 4) {
                    ForEach(WatchSwimSetup.poolLengths, id: \.self) { poolLengthButton($0) }
                }
            }
            Text("Water lock starts automatically. Hold the Digital Crown to unlock.")
                .watchCaption()
                .foregroundStyle(WatchTone.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Water lock & screen help") { helpPresented = true }
                .watchCaptionSemibold()
                .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
        }
    }

    func poolLengthButton(_ meters: Double) -> some View {
        Button {
            lapLength = meters
            location = .pool(lapLength: meters)
        } label: {
            Text(verbatim: WatchSwimSetup.poolName(meters))
                .watchCaptionSemibold()
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(lapLength == meters ? WatchTone.accentSoft : WatchTone.surface,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(lapLength == meters ? WatchTone.accent : Color.clear, lineWidth: 2))
        }
        .buttonStyle(.watchTap)
        .accessibilityLabel(Text("\(WatchSwimSetup.poolName(meters)) pool"))
        .accessibilityAddTraits(lapLength == meters ? .isSelected : [])
    }
}
