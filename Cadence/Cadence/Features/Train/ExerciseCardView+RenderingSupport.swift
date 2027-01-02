import SwiftUI

extension ExerciseCardView {
    @ViewBuilder
    func setIndexBadge(_ label: String, isWarmup: Bool, isDrop: Bool = false) -> some View {
        Group {
            if isWarmup {
                Text("W").font(CadenceType.captionSemibold).foregroundStyle(CadenceTheme.attentionText)
                    .frame(minWidth: SetCol.badge, minHeight: SetCol.badge).background(.orange.opacity(0.15), in: Circle())
            } else if isDrop {
                Text("D").font(CadenceType.captionSemibold).foregroundStyle(.purple)
                    .frame(minWidth: SetCol.badge, minHeight: SetCol.badge).background(.purple.opacity(0.15), in: Circle())
            } else {
                Text(label).font(CadenceType.bodyMedium).monospacedDigit()
            }
        }
        .frame(width: SetCol.num, alignment: .leading)
    }
}
