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
                if store.isSupporter {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Thank you for your support!", systemImage: "heart.fill")
                            .foregroundStyle(.pink)
                            .font(CadenceType.bodySemibold)
                        Text("Cladiron stays independent, privacy-first, and ad-free because of people like you.")
                            .font(CadenceType.body)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Cladiron is open source, privacy-first, and ad-free. An optional contribution supports continued development — it's never required, and it unlocks nothing you don't already have.")
                        .font(CadenceType.body)
                        .foregroundStyle(.secondary)
                }
            }

            if let product = store.product {
                Section("Contribute to development") {
                    purchaseRow(product)
                }
            } else {
                Section {
                    Text("Support options aren't available yet. Please check back soon.")
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Text("The contribution is optional, one-time, and unlocks nothing. By contributing you agree to the Terms and Privacy Policy (see About).")
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
            } footer: {
                Text("Supporter status is recorded on this device after a successful contribution. Consumable contributions are not restorable through Apple’s purchase history.")
            }
        }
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
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(product.displayName).font(CadenceType.body).foregroundStyle(.primary)
                    if !product.description.isEmpty {
                        Text(product.description)
                            .font(CadenceType.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                Spacer(minLength: 12)
                if store.purchasingID == product.id {
                    ProgressView()
                } else {
                    Text(product.displayPrice).fontWeight(.semibold)
                }
            }
        }
        .disabled(store.purchasingID != nil)
        .accessibilityIdentifier("contribution.buy.\(product.id)")
        .accessibilityLabel("Contribute \(product.displayName) for \(product.displayPrice)")
        .accessibilityHint(product.description)
    }
}
