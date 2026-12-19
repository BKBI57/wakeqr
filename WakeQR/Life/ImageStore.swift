import SwiftUI
import PhotosUI
import UIKit

/// Photos picked for meals, foods, exercises and routine blocks, saved next to life.json.
enum ImageStore {
    static var folder: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LifeImages", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Downscales to 900 px and stores as JPEG. Returns the file name to keep in the data.
    static func save(_ data: Data) -> String? {
        guard let image = UIImage(data: data) else { return nil }
        let maxSide: CGFloat = 900
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        guard let jpeg = resized.jpegData(compressionQuality: 0.8) else { return nil }
        let name = UUID().uuidString + ".jpg"
        do {
            try jpeg.write(to: folder.appendingPathComponent(name), options: .atomic)
            return name
        } catch { return nil }
    }

    static func load(_ name: String?) -> UIImage? {
        guard let name else { return nil }
        return UIImage(contentsOfFile: folder.appendingPathComponent(name).path)
    }

    static func delete(_ name: String?) {
        guard let name else { return }
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
    }
}

/// A saved photo, or a tinted SF Symbol when there is none.
struct Thumb: View {
    let file: String?
    let icon: String
    var tint: Color = Theme.accent
    var size: CGFloat = 44

    var body: some View {
        Group {
            if let img = ImageStore.load(file) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                Image(systemName: icon)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(tint.opacity(0.16))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

/// "Choose photo" / "Remove photo" row used by every editor.
struct PhotoField: View {
    @Binding var file: String?
    var icon: String
    @State private var item: PhotosPickerItem?

    var body: some View {
        HStack(spacing: 14) {
            Thumb(file: file, icon: icon, size: 56)
            VStack(alignment: .leading, spacing: 8) {
                PhotosPicker(selection: $item, matching: .images) {
                    Label(file == nil ? "اختار صورة" : "غيّر الصورة", systemImage: "photo")
                }
                if file != nil {
                    Button(role: .destructive) {
                        ImageStore.delete(file)
                        file = nil
                    } label: { Label("شيل الصورة", systemImage: "trash") }
                }
            }
            .font(.subheadline)
        }
        .onChange(of: item) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self), let name = ImageStore.save(data) {
                    ImageStore.delete(file)
                    file = name
                }
                item = nil
            }
        }
    }
}
