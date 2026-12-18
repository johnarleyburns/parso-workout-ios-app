import SwiftUI
import CadenceCore
import CadencePhoneFeatures

/// In-context priming before the HealthKit system sheet (FR-4.1, NFR-3).
struct HealthPrimingView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    let onResult: (HealthAuthorizationStatus) -> Void
    @State private var requesting = false

    var body: some View {
        NavigationStack {
            CadenceAdaptivePage { _ in
                ScrollView {
                    VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                        Image(systemName: "heart.text.square.fill")
                            .cadenceFont(.title)
                            .foregroundStyle(CadenceTheme.destructive)
                            .frame(width: 48, height: 48, alignment: .leading)
                            .accessibilityHidden(true)
                        Text("Connect Apple Health")
                            .cadenceFont(.title)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                            primingRow("figure.walk", String(localized: "Read your steps and daily activity to show them on Today."))
                            primingRow("figure.run", String(localized: "Import workouts and heart rate recorded by your Apple Watch."))
                            primingRow("square.and.arrow.up", String(localized: "Save a summary of your strength workouts back to Health."))
                        }
                        .cadenceCard()
                        Text("Cladiron requests only what it needs, and your health data never leaves your device.")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            requestAuthorization()
                        } label: {
                            Text(requesting ? "Requesting…" : "Continue")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CadencePrimaryButtonStyle())
                        .disabled(requesting)
                        .accessibilityIdentifier("health.priming.continue")
                    }
                    .padding(.top, CadenceTheme.pageTopInset)
                    .padding(.bottom, CadenceTheme.pageBottomInset)
                    .frame(maxWidth: DashboardLayoutPolicy.centeredMaxWidth,
                           alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .top)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Not now") { dismiss() }
                }
            }
        }
    }

    private func primingRow(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
            Image(systemName: symbol)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(width: CadenceTheme.rowIconColumn)
                .accessibilityHidden(true)
            Text(text)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .top)
    }

    private func requestAuthorization() {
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
    }
}
