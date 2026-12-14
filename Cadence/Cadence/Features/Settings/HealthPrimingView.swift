import SwiftUI
import CadenceCore

/// In-context priming before the HealthKit system sheet (FR-4.1, NFR-3).
struct HealthPrimingView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    let onResult: (HealthAuthorizationStatus) -> Void
    @State private var requesting = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Image(systemName: "heart.text.square.fill")
                    .scaledSystemFont(64, relativeTo: .largeTitle)
                    .foregroundStyle(.pink)
                    .padding(.top, 24)
                Text("Connect Apple Health")
                    .font(CadenceType.title)
                VStack(alignment: .leading, spacing: 16) {
                    primingRow("figure.walk", String(localized: "Read your steps and daily activity to show them on Today."))
                    primingRow("figure.run", String(localized: "Import workouts and heart rate recorded by your Apple Watch."))
                    primingRow("square.and.arrow.up", String(localized: "Save a summary of your strength workouts back to Health."))
                }
                .padding(.horizontal)
                Text("Cladiron requests only what it needs, and your health data never leaves your device.")
                    .font(CadenceType.caption).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                Spacer()
                Button {
                    Task {
                        requesting = true
                        let status = await model.health.requestAuthorization()
                        requesting = false
                        if status == .authorized {
                            model.startHealthWorkoutObservation()
                            Task { await model.requestCardioImport(.authorization) }
                        }
                        onResult(status)
                        dismiss()
                    }
                } label: {
                    Text(requesting ? "Requesting…" : "Continue")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(requesting)
                .padding(.horizontal)
                .accessibilityIdentifier("health.priming.continue")
            }
            .padding(.bottom)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Not now") { dismiss() }
                }
            }
        }
    }

    private func primingRow(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).foregroundStyle(.tint).frame(width: 28)
            Text(text)
            Spacer()
        }
    }
}
