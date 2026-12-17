import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// The Watch List reserves a tall minimum row height by default. Home choices
/// are compact cards, so their own padding defines the spacing instead of
/// leaving a large gap between every row.
struct WatchCompactHomeList: ViewModifier {
    func body(content: Content) -> some View {
        content
            .listStyle(.plain)
            .environment(\.defaultMinListRowHeight, 0)
    }
}

/// Attach outside the List's lazy rows so navigation destinations are always
/// registered, and the home toolbar stays anchored to the screen corners.
struct WatchHomeStartNavigation: ViewModifier {
    @Binding var selection: WatchHomeWorkoutSelection
    let quickLiftDestination: () -> AnyView
    let quickCardioDestination: () -> AnyView
    let cardioDestination: (CardioType) -> AnyView
    let suggestedCardioDestination: () -> AnyView

    func body(content: Content) -> some View {
        content
        .navigationDestination(item: Binding(
            get: { selection.launchChoice },
            set: { if $0 == nil { selection.dismissStart() } })) { choice in
                destination(for: choice)
            }
    }

    @ViewBuilder
    private func destination(for choice: HomeWorkoutStartChoice) -> some View {
        switch choice {
        case .strength(.quick):
            quickLiftDestination()
        case .strength(.suggested):
            WatchHomeSuggestedStrengthView()
        case .quickCardio:
            quickCardioDestination()
        case .cardio(let type):
            if let cardio = type.cardioType { cardioDestination(cardio) }
        case .suggestedCardio:
            suggestedCardioDestination()
        }
    }
}

/// Starts the generic indoor cardio recorder on appear, with no setup,
/// warm-up, or countdown screen in between. A failed launch exposes the
/// existing recovery message and a manual Try Again action instead of
/// auto-restarting in a loop.
struct WatchQuickCardioStartView: View {
    let onStart: () -> String?
    @State private var started = false
    @State private var failure: String?

    init(_ onStart: @escaping () -> String?) {
        self.onStart = onStart
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                if let failure {
                    Text(LocalizedStringKey(failure))
                        .font(WatchType.body)
                        .foregroundStyle(WatchTone.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Try Again") {
                        attemptStart()
                    }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .accessibilityIdentifier("watch.quickCardio.retry")
                } else {
                    ProgressView()
                    Text("Starting cardio…")
                        .font(WatchType.bodySemibold)
                        .foregroundStyle(WatchTone.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WatchTone.canvas.ignoresSafeArea())
        .onAppear {
            guard !started else { return }
            attemptStart()
        }
        .accessibilityIdentifier("watch.quickCardio")
    }

    private func attemptStart() {
        started = true
        failure = onStart()
    }
}
