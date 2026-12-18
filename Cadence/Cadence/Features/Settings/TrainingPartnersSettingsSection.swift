import SwiftUI
import SwiftData
import CadenceCore

/// Settings-owned training partner roster. Archiving keeps historical set
/// attribution but removes the person from every future partner picker.
struct TrainingPartnersSettingsSection: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<Person> { !$0.isMe && !$0.isArchived },
           sort: \Person.name) private var trainingPartners: [Person]
    @State private var partnerPendingDeletion: Person?
    @State private var showDeleteConfirmation = false

    var body: some View {
        Section {
            if trainingPartners.isEmpty {
                Text("No training partners yet.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(minHeight: 44)
            } else {
                ForEach(trainingPartners) { partner in
                    HStack(spacing: CadenceTheme.rowGap) {
                        Image(systemName: "person.fill")
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .frame(width: CadenceTheme.rowIconColumn)
                            .accessibilityHidden(true)
                        Text(partner.name)
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Spacer(minLength: 0)
                        Button {
                            partnerPendingDeletion = partner
                            showDeleteConfirmation = true
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(CadenceTheme.destructive)
                                .frame(minWidth: CadenceTheme.hitTarget,
                                       minHeight: CadenceTheme.hitTarget)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Delete \(partner.name)")
                        .accessibilityIdentifier("settings.partner.delete.\(partner.name)")
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                }
            }
        } header: {
            CadenceSectionHeader("Training partners")
                .accessibilityIdentifier("settings.section.partners")
        }
        .alert("Delete training partner?", isPresented: $showDeleteConfirmation,
               presenting: partnerPendingDeletion) { partner in
            Button("Cancel", role: .cancel) { partnerPendingDeletion = nil }
            Button("Delete", role: .destructive) {
                archive(partner)
                partnerPendingDeletion = nil
            }
            .accessibilityIdentifier("settings.partner.deleteConfirm")
        } message: { partner in
            Text("Are you sure you want to delete \(partner.name)? Their past workout attribution is kept, but they will no longer appear in future partner pickers.")
        }
    }

    private func archive(_ partner: Person) {
        partner.isArchived = true
        partner.updatedAt = Date()
        try? modelContext.save()
    }
}
