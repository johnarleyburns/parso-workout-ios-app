import SwiftUI
import CadenceCore

extension ExercisePickerView {
    enum FindCreator: Identifiable {
        case exercise(initialName: String)
        case pose

        var id: String {
            switch self {
            case .exercise: return "exercise"
            case .pose: return "pose"
            }
        }
    }

    @ViewBuilder
    func findCreatorSheet(_ creator: FindCreator) -> some View {
        switch creator {
        case .exercise(let initialName):
            CustomExerciseEditView(initialName: initialName) { _ in
                appModel.pushSettingsContext()
            }
        case .pose:
            CustomYogaPoseEditView()
        }
    }
}
