import PhotosUI
import SwiftUI

struct CustomFoodEditor: View {
    @Environment(RecipeStore.self) private var library
    @Environment(\.dismiss) private var dismiss

    @State private var draft: CustomFood
    let isNew: Bool
    @State private var nutrients: NutrientDraft
    @State private var photoItem: PhotosPickerItem?
    @State private var photoJPEG: Data?
    @State private var removedPhoto = false
    @State private var servingText: String

    init(draft: CustomFood, isNew: Bool) {
        _draft = State(initialValue: draft)
        _nutrients = State(initialValue: NutrientDraft(draft.per100g))
        _servingText = State(initialValue: draft.servingGrams.map { NutrientParsing.format($0) } ?? "")
        self.isNew = isNew
    }

    var body: some View {
        Form {
            Section {
                if let photoJPEG, let image = UIImage(data: photoJPEG) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 120, maxHeight: 320)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                } else if !removedPhoto, let url = library.imageURL(fileName: draft.imageFile) ?? draft.remoteImageURL.flatMap(URL.init(string:)) {
                    ThumbnailImage(url: url, maxPixel: 900, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 120, maxHeight: 320)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label(hasPhoto ? "Change photo" : "Add photo", systemImage: "photo")
                }
                if hasPhoto {
                    Button("Remove photo", role: .destructive) {
                        photoJPEG = nil
                        photoItem = nil
                        removedPhoto = true
                    }
                }
            }
            Section("Food") {
                TextField("Name", text: $draft.name)
                TextField("Brand, optional", text: optional(\.brand))
                TextField("Notes, optional", text: optional(\.notes), axis: .vertical)
                    .lineLimit(2 ... 4)
            }
            Section {
                TextField("Serving name, such as 1 scoop", text: optional(\.servingLabel))
                TextField("Serving grams", text: $servingText)
                    .keyboardType(.decimalPad)
            } header: {
                Text("Serving")
            } footer: {
                Text("Optional. Logging can start from this serving instead of 100 g.")
            }
            Section("Per 100 g") {
                NutrientFields(draft: $nutrients, basis: .per100g)
            }
        }
        .navigationTitle(isNew ? "New food" : "Edit food")
        .navigationBarTitleDisplayMode(.inline)
        .gymBroKeyboardDismiss()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                guard let photo = try? await item.loadTransferable(type: RecipePhotoTransfer.self),
                      let jpeg = RecipeImageStore.jpeg(from: photo.data, maxPixel: 1200)
                else { return }
                photoJPEG = jpeg
                removedPhoto = false
            }
        }
    }

    private var hasPhoto: Bool {
        photoJPEG != nil || (!removedPhoto && (draft.imageFile != nil || draft.remoteImageURL != nil))
    }

    private func optional(_ keyPath: WritableKeyPath<CustomFood, String?>) -> Binding<String> {
        Binding(
            get: { draft[keyPath: keyPath] ?? "" },
            set: { draft[keyPath: keyPath] = $0 }
        )
    }

    private func save() {
        var food = draft
        food.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        food.brand = draft.brand?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfBlank
        food.notes = draft.notes?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfBlank
        food.servingLabel = draft.servingLabel?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfBlank
        food.servingGrams = NutrientParsing.double(from: servingText)
        food.per100g = nutrients.nutrients()
        if removedPhoto, photoJPEG == nil {
            library.deleteImage(fileName: food.imageFile)
            food.imageFile = nil
            food.remoteImageURL = nil
        }
        if let photoJPEG, let name = library.storeImage(photoJPEG) {
            let previous = food.imageFile
            food.imageFile = name
            food.remoteImageURL = nil
            if previous != name { library.deleteImage(fileName: previous) }
        }
        library.save(food)
        GymBroHaptics.success()
        dismiss()
    }
}
