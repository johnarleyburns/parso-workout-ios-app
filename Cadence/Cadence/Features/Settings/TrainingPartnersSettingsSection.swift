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
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(trainingPartners) { partner in
                    HStack {
                        Label(partner.name, systemImage: "person.fill")
                        Spacer()
                        Button {
                            partnerPendingDeletion = partner
                            showDeleteConfirmation = true
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(.red)
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Delete \(partner.name)")
                        .accessibilityIdentifier("settings.partner.delete.\(partner.name)")
                    }
                }
            }
        } header: {
            Text("Training partners")
                .font(CadenceType.bodySemibold)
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
