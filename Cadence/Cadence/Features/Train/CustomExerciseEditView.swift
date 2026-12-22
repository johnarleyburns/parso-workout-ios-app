import SwiftUI
import SwiftData
import PhotosUI
import CadenceCore
import CadencePhoneFeatures

/// One form for creating and editing owner-authored exercises. The same fields
/// feed New from Find and Edit from an existing custom exercise, so a movement
/// always keeps its name, description, muscle roles, and up to two photos.
struct CustomExerciseEditView: View {
    enum Mode {
        case create(initialName: String)
        case edit(Exercise)
    }

    let mode: Mode
    var onSave: ((Exercise) -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var details = ""
    @State private var selectedEquipment: Equipment?
    @State private var selectedCategory: ExerciseCategory?
    @State private var selectedMechanics: Mechanics?
    @State private var selectedForce: Force?
    @State var selectedMuscleIDs: Set<String> = []
    @State var selectedSecondaryIDs: Set<String> = []
    @State private var photoData: [Data] = []
    @State private var photoImages: [CGImage?] = []
    @State private var photoKey = UUID()
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var saveError: String?

    init(exercise: Exercise, onSave: ((Exercise) -> Void)? = nil) {
        self.mode = .edit(exercise)
        self.onSave = onSave
    }

    init(initialName: String = "", onSave: ((Exercise) -> Void)? = nil) {
        self.mode = .create(initialName: initialName)
        self.onSave = onSave
    }

    private var editingExercise: Exercise? {
        if case .edit(let exercise) = mode { return exercise }
        return nil
    }

    private var isEditing: Bool { editingExercise != nil }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Exercise name", text: $name)
                        .textInputAutocapitalization(.words)
                        .accessibilityIdentifier("customExercise.name")
                }

                Section("Equipment") {
                    Picker("Equipment", selection: $selectedEquipment) {
                        Text("None").tag(Equipment?.none)
                        ForEach(Equipment.allCases) { eq in
                            Text(eq.displayName).tag(Optional(eq))
                        }
                    }
                    .pickerStyle(.menu)
                }

                primaryMusclesSection

                Section("Secondary Muscles") {
                    muscleGrid(selected: $selectedSecondaryIDs)
                }

                Section("Photos") {
                    photoRow
                }

                Section("Description") {
                    TextField("How to perform it, cues, or notes", text: $details,
                              axis: .vertical)
                        .lineLimit(3...8)
                        .accessibilityIdentifier("customExercise.description")
                }

                Section("Category") {
                    Picker("Movement Split", selection: $selectedCategory) {
                        Text("None").tag(ExerciseCategory?.none)
                        ForEach(ExerciseCategory.allCases) { cat in
                            Text(cat.localizedDisplayName).tag(Optional(cat))
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: selectedCategory) { _, cat in
                        if selectedMuscleIDs.isEmpty, let cat {
                            selectedMuscleIDs = Set(
                                MuscleGroup.defaults(forCategory: cat).map(\.rawValue))
                        }
                    }
                }

                Section("Mechanics") {
                    Picker("Mechanics", selection: $selectedMechanics) {
                        Text("None").tag(Mechanics?.none)
                        ForEach(Mechanics.allCases, id: \.self) { item in
                            Text(LocalizedStringKey(item.rawValue.capitalized))
                                .tag(Optional(item))
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Force") {
                    Picker("Force", selection: $selectedForce) {
                        Text("None").tag(Force?.none)
                        ForEach(Force.allCases, id: \.self) { item in
                            Text(LocalizedStringKey(item.rawValue.capitalized))
                                .tag(Optional(item))
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle(isEditing
                             ? LocalizedStringKey("Edit \(editingExercise?.name ?? "")")
                             : LocalizedStringKey("New Exercise"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(
                        systemImage: "checkmark",
                        label: isEditing ? LocalizedStringKey("Save") : LocalizedStringKey("Create"),
                        isEnabled: canSave,
                        accessibilityIdentifier: "customExercise.save") {
                            save()
                        }
                }
            }
            .onAppear(perform: load)
            .onChange(of: pickerItems) { _, items in
                loadPickerItems(items)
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
        .task(id: photoKey) {
            let data = photoData
            let bitmaps = await Task.detached(priority: .userInitiated) { () -> [DecodedImageBitmap?] in
                data.map { ImageBitmapDecoder.decode(data: $0, maxPixelSize: 360) }
            }.value
            guard !Task.isCancelled else { return }
            photoImages = bitmaps.map { $0?.makeCGImage() }
        }
    }

    @ViewBuilder
    private var photoRow: some View {
        let photoCount = photoData.count
        let hasPhotos = photoCount > 0
        if hasPhotos {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(photoData.enumerated()), id: \.offset) { index, _ in
                        Group {
                            if index < photoImages.count, let image = photoImages[index] {
                                Image(decorative: image, scale: 1, orientation: .up)
                                    .resizable()
                                    .scaledToFill()
                            } else {
                                ZStack {
                                    CadenceTheme.raisedSurface
                                    ProgressView()
                                }
                            }
                        }
                        .frame(width: 108, height: 108)
                        .clipShape(RoundedRectangle(cornerRadius: 10,
                                                    style: .continuous))
                        .overlay(alignment: .topTrailing) {
                            Button {
                                photoData.remove(at: index)
                                photoKey = UUID()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .cadenceFont(.bodySemibold)
                                    .foregroundStyle(.white, .black.opacity(0.65))
                                    .padding(6)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove photo")
                        }
                    }
                }
            }
        }
        PhotosPicker(selection: $pickerItems,
                     maxSelectionCount: max(1, 2 - photoCount),
                     matching: .images) {
            Label(hasPhotos ? "Add another photo" : "Add photos",
                  systemImage: "photo.badge.plus")
                .frame(minHeight: 44)
        }
        .disabled(photoCount >= 2)
        .accessibilityIdentifier("customExercise.addPhotos")
    }

    private func load() {
        switch mode {
        case .create(let initialName):
            name = initialName
            if let cat = ExerciseCategory.guess(fromName: initialName) {
                selectedCategory = cat
                selectedMuscleIDs = Set(
                    MuscleGroup.defaults(forCategory: cat).map(\.rawValue))
            }
        case .edit(let exercise):
            name = exercise.name
            details = exercise.instructions.joined(separator: "\n")
            selectedEquipment = exercise.equipmentValue
            selectedCategory = exercise.categoryValue
            selectedMechanics = exercise.mechanicsValue
            selectedForce = exercise.forceValue
            selectedMuscleIDs = Set(
                MuscleGroup.canonicalize(exercise.primaryMuscles).map(\.rawValue))
            selectedSecondaryIDs = Set(
                MuscleGroup.canonicalize(exercise.secondaryMuscles).map(\.rawValue))
            photoData = exercise.customPhotoData
            photoKey = UUID()
        }
    }

    private func loadPickerItems(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        Task { @MainActor in
            var loaded: [Data] = []
            for item in items {
                guard let raw = try? await item.loadTransferable(type: Data.self) else { continue }
                let compressed = await Task.detached(priority: .userInitiated) {
                    CustomPhotoCompressor.compress(raw)
                }.value
                guard let compressed else { continue }
                loaded.append(compressed)
            }
            photoData = Array((photoData + loaded).prefix(2))
            photoKey = UUID()
            pickerItems = []
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let instructions = details.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? [] : [details.trimmingCharacters(in: .whitespacesAndNewlines)]
        do {
            let saved: Exercise
            if let exercise = editingExercise {
                saved = try WorkoutRepository.updateExercise(
                    exercise,
                    category: selectedCategory,
                    equipment: selectedEquipment,
                    mechanics: selectedMechanics,
                    force: selectedForce,
                    primaryMuscles: Array(selectedMuscleIDs),
                    secondaryMuscles: Array(selectedSecondaryIDs),
                    name: trimmed,
                    instructions: instructions,
                    customPhotoData: photoData,
                    in: context)
            } else {
                saved = try WorkoutRepository.createCustomExercise(
                    named: trimmed,
                    category: selectedCategory,
                    equipment: selectedEquipment,
                    mechanics: selectedMechanics,
                    force: selectedForce,
                    primaryMuscles: Array(selectedMuscleIDs),
                    secondaryMuscles: Array(selectedSecondaryIDs),
                    instructions: instructions,
                    customPhotoData: photoData,
                    in: context)
            }
            ExerciseImagePipeline.shared.invalidate(exerciseID: saved.id)
            onSave?(saved)
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}
