import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// A barbell seen from the front, loaded the same on both ends.
struct BarbellPlateDiagram: View {
    let perSide: [Double]
    let unit: MeasurementUnitPreference

    private let height: CGFloat = 104

    var body: some View {
        GeometryReader { proxy in
            let layout = BarbellDiagramLayout(perSide: perSide, unit: unit, width: Double(proxy.size.width))
            HStack(spacing: 0) {
                sleeve(layout.left, width: layout.sleeveWidth, alignment: .trailing)
                collar
                Rectangle()
                    .fill(CadenceTheme.textTertiary)
                    .frame(height: 5)
                    .frame(maxWidth: .infinity)
                collar
                sleeve(layout.right, width: layout.sleeveWidth, alignment: .leading)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(height: height)
        // Both ends are the same, so the picture never needs mirroring.
        .environment(\.layoutDirection, .leftToRight)
    }

    private var collar: some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(CadenceTheme.textSecondary)
            .frame(width: 6, height: 22)
    }

    private func sleeve(_ plates: [BarbellDiagramLayout.Plate], width: Double,
                        alignment: Alignment) -> some View {
        ZStack(alignment: alignment) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(CadenceTheme.textSecondary)
                .frame(height: 11)
            HStack(spacing: BarbellDiagramLayout.gap) {
                ForEach(Array(plates.enumerated()), id: \.offset) { _, plate in
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(color(plate.tone))
                        .frame(width: plate.thickness, height: height * plate.diameter)
                }
            }
            .padding(.horizontal, BarbellDiagramLayout.gap)
        }
        .frame(width: width)
    }

    private func color(_ tone: BarbellDiagramLayout.Tone) -> Color {
        switch tone {
        case .heavy: return CadenceTheme.pace
        case .medium: return CadenceTheme.strength
        case .light: return CadenceTheme.warning
        }
    }
}
