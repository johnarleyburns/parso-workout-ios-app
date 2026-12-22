import SwiftUI
import SwiftData
import PhotosUI
import CadenceCore
import CadencePhoneFeatures

/// Owner-authored asana editor used by Find → Poses → New. Poses saved here are
/// merged into the in-memory catalog for browsing and routine building; the
/// stored row remains the source of truth for the backup archive.
struct CustomYogaPoseEditView: View {
    var onSave: ((CustomYogaPose) -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var sanskritName = ""
    @State private var details = ""
    @State private var selectedItem: PhotosPickerItem?
    @State private var imageData: Data?
    @State private var previewImage: CGImage?
    @State private var imageKey = UUID()
    @State private var holdSeconds = 30
    @State private var saveError: String?

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        let hasPhoto = imageData != nil
        NavigationStack {
            Form {
                Section("Pose") {
                    TextField("Name", text: $name)
                        .textInputAutocapitalization(.words)
                        .accessibilityIdentifier("customPose.name")
                    TextField("Sanskrit name", text: $sanskritName)
                        .textInputAutocapitalization(.words)
                        .accessibilityIdentifier("customPose.sanskrit")
                }

                Section("Description") {
                    TextField("Cues, modifications, or how to practice it",
                              text: $details, axis: .vertical)
                        .lineLimit(3...10)
                        .accessibilityIdentifier("customPose.description")
                }

                Section("Photo") {
                    if imageData != nil {
                        Group {
                            if let previewImage {
                                Image(decorative: previewImage, scale: 1, orientation: .up)
                                    .resizable()
                                    .scaledToFit()
                            } else {
                                ProgressView()
                                    .frame(maxWidth: .infinity, minHeight: 120)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: 240)
                        .clipShape(RoundedRectangle(cornerRadius: CadenceTheme.cardRadius,
                                                    style: .continuous))
                        .overlay(alignment: .topTrailing) {
                            Button {
                                self.imageData = nil
                                previewImage = nil
                                imageKey = UUID()
                                selectedItem = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .cadenceFont(.bodySemibold)
                                    .foregroundStyle(CadenceTheme.textPrimary,
                                                     CadenceTheme.raisedSurface)
                                    .frame(minWidth: CadenceTheme.hitTarget,
                                           minHeight: CadenceTheme.hitTarget)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove photo")
                        }
                    }
                    PhotosPicker(selection: $selectedItem, matching: .images) {
                        Label(hasPhoto ? "Replace photo" : "Add photo",
                              systemImage: "photo.badge.plus")
                            .frame(minHeight: CadenceTheme.hitTarget)
                    }
                    .accessibilityIdentifier("customPose.addPhoto")
                }

                Section("Default hold") {
                    Stepper("Hold: \(holdSeconds) sec", value: $holdSeconds, in: 1...600)
                        .accessibilityIdentifier("customPose.hold")
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("New Pose")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Save") { save() }
                        .disabled(!canSave)
                        .accessibilityIdentifier("customPose.save")
                }
            }
            .onChange(of: selectedItem) { _, item in
                load(item)
            }
            .alert("Couldn't save", isPresented: Binding(
                get: { saveError != nil },
                set: { if !$0 { saveError = nil } })) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text(saveError ?? "")
                }
        }
        .presentationDetents([.large])
        .task(id: imageKey) {
            guard let data = imageData else {
                previewImage = nil
                return
            }
            let bitmap = await Task.detached(priority: .userInitiated) {
                ImageBitmapDecoder.decode(data: data, maxPixelSize: 900)
            }.value
            guard !Task.isCancelled else { return }
            previewImage = bitmap?.makeCGImage()
        }
    }

    private func load(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task { @MainActor in
            guard let raw = try? await item.loadTransferable(type: Data.self) else { return }
            let compressed = await Task.detached(priority: .userInitiated) {
                CustomPhotoCompressor.compress(raw)
            }.value
            guard !Task.isCancelled else { return }
            imageData = compressed
            imageKey = UUID()
        }
    }

    private func save() {
        do {
            let pose = try CustomYogaPoseStore.create(
                name: name,
                sanskritName: sanskritName,
                details: details,
                imageData: imageData,
                defaultHoldSeconds: holdSeconds,
                in: context)
            onSave?(pose)
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}
