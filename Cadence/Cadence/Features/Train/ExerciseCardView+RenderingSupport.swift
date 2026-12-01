import SwiftUI

extension ExerciseCardView {
    @ViewBuilder
    func setIndexBadge(_ label: String, isWarmup: Bool, isDrop: Bool = false) -> some View {
        Group {
            if isWarmup {
                Text("W").font(.caption2.weight(.bold)).foregroundStyle(.orange)
                    .frame(width: SetCol.badge, height: SetCol.badge).background(.orange.opacity(0.15), in: Circle())
            } else if isDrop {
                Text("D").font(.caption2.weight(.bold)).foregroundStyle(.purple)
                    .frame(width: SetCol.badge, height: SetCol.badge).background(.purple.opacity(0.15), in: Circle())
            } else {
                Text(label).font(.subheadline.weight(.medium)).monospacedDigit()
            }
        }
        .frame(width: SetCol.num, alignment: .leading)
    }
}
