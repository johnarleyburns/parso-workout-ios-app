import SwiftUI
import StoreKit

/// One optional $29.99 development contribution. If the user has contributed, the
/// view shows a thank-you. If the product is unavailable, it shows a gentle
/// placeholder. Reached from Settings and from the Home contribution toast.
struct ContributionSupportView: View {
    /// `@Observable` store — reading its properties here tracks changes for updates.
    let store: ContributionStore
    @Environment(\.dismiss) private var dismiss
    var showsDoneButton = false

    var body: some View {
        List {
            Section {
                Text("Cladiron is open source, privacy-first, and ad-free. An optional contribution supports continued development — it's never required, and it unlocks nothing you don't already have.")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let product = store.product {
                Section {
                    purchaseRow(product)
                } header: {
                    CadenceSectionHeader("Contribute to development")
                }
            } else {
                Section {
                    Text("Support options aren't available yet. Please check back soon.")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
            }

            if store.isSupporter {
                Section {
                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        Label("Thank you for your support!", systemImage: "heart.fill")
                            .foregroundStyle(CadenceTheme.accentText)
                            .cadenceFont(.bodySemibold)
                        Text("Cladiron stays independent, privacy-first, and ad-free because of people like you.")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                }
            }

            if let message = store.lastError {
                Section {
                    Text(message)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.destructive)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("contribution.error")
                }
            }

            Section {
                Text("The contribution is optional, one-time, and unlocks nothing. By contributing you agree to the Terms and Privacy Policy (see About).")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            } footer: {
                Text("Supporter status is recorded on this device after a successful contribution. Consumable contributions are not restorable through Apple’s purchase history.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Support Cladiron")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("contribution.support")
        .toolbar {
            if showsDoneButton {
                ToolbarItem(placement: .confirmationAction) { CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() } }
            }
        }
    }

    @ViewBuilder
    private func purchaseRow(_ product: Product) -> some View {
        Button {
            Task { _ = try? await store.purchase() }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: CadenceTheme.rowGap) {
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text(product.displayName)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    if !product.description.isEmpty {
                        Text(product.description)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 12)
                if store.purchasingID == product.id {
                    ProgressView()
                } else {
                    Text(product.displayPrice)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                        .monospacedDigit()
                }
            }
            .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(store.purchasingID != nil)
        .accessibilityIdentifier("contribution.buy.\(product.id)")
        .accessibilityLabel("Contribute \(product.displayName) for \(product.displayPrice)")
        .accessibilityHint(product.description)
    }
}
